import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import {
  assertMercadoPagoEnvironment,
  buildPreferenceBody,
  buildWebhookUrl,
  createPreference,
  getMercadoPagoEnvironment,
  resolveCheckoutUrl,
  searchPayments,
  statusRank,
  type MercadoPagoEnvironment,
} from '../_shared/mercadopago.ts';
import { processMercadoPagoPayment } from '../_shared/payment_processor.ts';
import { userHasActiveSubscription } from '../_shared/subscriptions.ts';

class CheckoutError extends Error {
  status: number;

  constructor(message: string, status = 400) {
    super(message);
    this.status = status;
  }
}

const PENDING_WINDOW_MS = 30 * 60 * 1000;
const RATE_WINDOW_MS = 10 * 60 * 1000;
const RATE_LIMIT = 8;

function assertTestStoreConfigured(
  environment: MercadoPagoEnvironment,
  storeId: string,
): void {
  if (environment !== 'test') return;
  const allowed = (Deno.env.get('MERCADOPAGO_TEST_STORE_ID') ?? '')
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean);
  if (allowed.length === 0) {
    throw new CheckoutError(
      'Checkout de teste indisponivel: loja de teste nao configurada.',
      409,
    );
  }
  if (!allowed.includes(storeId)) {
    throw new CheckoutError(
      'Esta loja nao esta autorizada a testar o Mercado Pago.',
      409,
    );
  }
}

async function resolveStoreId(
  service: SupabaseClient,
  userId: string,
  requestedStoreId: string,
): Promise<string> {
  if (requestedStoreId) {
    const { data: membership } = await service
      .from('store_members')
      .select('store_id')
      .eq('store_id', requestedStoreId)
      .eq('user_id', userId)
      .maybeSingle();
    if (membership?.store_id) return membership.store_id;

    const { data: owned } = await service
      .from('stores')
      .select('id')
      .eq('id', requestedStoreId)
      .eq('owner_id', userId)
      .is('deleted_at', null)
      .maybeSingle();
    if (owned?.id) return owned.id;

    throw new CheckoutError('Loja nao encontrada ou sem permissao.', 403);
  }

  const { data: member } = await service
    .from('store_members')
    .select('store_id')
    .eq('user_id', userId)
    .order('created_at', { ascending: true })
    .limit(1)
    .maybeSingle();
  if (member?.store_id) return member.store_id;

  const { data: store } = await service
    .from('stores')
    .select('id')
    .eq('owner_id', userId)
    .is('deleted_at', null)
    .order('created_at', { ascending: true })
    .limit(1)
    .maybeSingle();
  if (store?.id) return store.id;

  throw new CheckoutError('Nenhuma loja encontrada para este usuario.', 400);
}

function pendingUrlFromPayload(
  environment: MercadoPagoEnvironment,
  payload: Record<string, unknown> | null | undefined,
): string | null {
  if (!payload) return null;
  return resolveCheckoutUrl(
    environment,
    typeof payload.init_point === 'string' ? payload.init_point : undefined,
    typeof payload.sandbox_init_point === 'string'
      ? payload.sandbox_init_point
      : undefined,
  );
}

async function handleVerify(
  service: SupabaseClient,
  userId: string,
  body: Record<string, unknown>,
) {
  let sessionId = String(
    body.session_id ?? body.external_reference ?? '',
  ).trim();
  const requestedProduct = String(body.product ?? '').trim();
  const courseId = String(body.course_id ?? '').trim();
  const storeId = String(body.store_id ?? '').trim();
  const since = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000).toISOString();
  const environment = getMercadoPagoEnvironment();
  assertMercadoPagoEnvironment(environment);

  if (!sessionId) {
    if (requestedProduct === 'vip_suppliers') {
      const { data } = await service
        .from('vip_supplier_purchases')
        .select('id')
        .eq('user_id', userId)
        .eq('provider', 'mercadopago')
        .eq('environment', environment)
        .neq('status', 'failed')
        .gte('created_at', since)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      sessionId = String(data?.id ?? '');
    } else if (requestedProduct === 'academy_course') {
      let query = service
        .from('academy_orders')
        .select('id')
        .eq('user_id', userId)
        .eq('provider', 'mercadopago')
        .neq('status', 'failed');
      if (courseId) query = query.eq('course_id', courseId);
      const { data } = await query
        .gte('created_at', since)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      sessionId = String(data?.id ?? '');
    } else {
      let query = service
        .from('checkout_sessions')
        .select('id')
        .eq('created_by', userId)
        .eq('provider', 'mercadopago')
        .eq('environment', environment)
        .neq('status', 'failed');
      if (storeId) query = query.eq('store_id', storeId);
      const { data } = await query
        .gte('created_at', since)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      sessionId = String(data?.id ?? '');
    }

    if (!sessionId) {
      return jsonResponse({
        ok: true,
        found: false,
        session_id: null,
        product: requestedProduct || 'subscription',
        status: 'pending',
        approved: false,
        environment,
      });
    }
  }

  let product = 'subscription';
  let storedStatus: string | null = null;

  const { data: session } = await service
    .from('checkout_sessions')
    .select('id, created_by, provider_preference_id, status')
    .eq('id', sessionId)
    .eq('provider', 'mercadopago')
    .maybeSingle();

  if (session) {
    if (session.created_by !== userId) {
      throw new CheckoutError('Sessao de checkout nao encontrada.', 404);
    }
    storedStatus = String(session.status ?? '');
  } else {
    const { data: vip } = await service
      .from('vip_supplier_purchases')
      .select('id, user_id, preference_id, status')
      .eq('id', sessionId)
      .eq('provider', 'mercadopago')
      .maybeSingle();

    if (vip) {
      if (vip.user_id !== userId) {
        throw new CheckoutError('Sessao de checkout nao encontrada.', 404);
      }
      product = 'vip_suppliers';
      storedStatus = String(vip.status ?? '');
    } else {
      const { data: order } = await service
        .from('academy_orders')
        .select('id, user_id, checkout_payload, status')
        .eq('id', sessionId)
        .eq('provider', 'mercadopago')
        .maybeSingle();
      if (!order || order.user_id !== userId) {
        throw new CheckoutError('Sessao de checkout nao encontrada.', 404);
      }
      product = 'academy_course';
      storedStatus = String(order.status ?? '');
    }
  }

  const search = await searchPayments({ externalReference: sessionId, limit: 50 });
  const payments = search.results ?? [];
  if (payments.length === 0) {
    const alreadyApproved =
      storedStatus === 'approved' ||
      storedStatus === 'paid' ||
      storedStatus === 'active';
    return jsonResponse({
      ok: true,
      found: true,
      session_id: sessionId,
      product,
      status: alreadyApproved ? 'approved' : 'pending',
      approved: alreadyApproved,
      environment,
    });
  }

  let best = null as Awaited<
    ReturnType<typeof processMercadoPagoPayment>
  > | null;
  let lastIgnored: string | null = null;
  for (const payment of payments) {
    const result = await processMercadoPagoPayment(service, payment, {
      environment,
    });
    if (!result.ok) {
      lastIgnored = result.ignored ?? null;
      continue;
    }
    if (
      !best ||
      statusRank(result.effectiveStatus) > statusRank(best.effectiveStatus)
    ) {
      best = result;
    }
  }

  if (!best) {
    return jsonResponse({
      ok: false,
      found: true,
      session_id: sessionId,
      product,
      status: 'pending',
      approved: false,
      ignored: lastIgnored ?? 'payment_not_processed',
      environment,
    });
  }

  return jsonResponse({
    ok: true,
    found: true,
    session_id: sessionId,
    product,
    status: best?.effectiveStatus ?? 'pending',
    approved: best?.effectiveStatus === 'approved',
    ignored: best?.ignored ?? null,
    session_status: best?.sessionStatus ?? null,
    order_status: best?.orderStatus ?? null,
    access_status: best?.accessStatus ?? null,
    environment,
  });
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  let user;
  try {
    user = await requireUser(req);
  } catch (error) {
    if (String(error).includes('Unauthorized')) {
      return errorResponse('Entre novamente para pagar.', 401);
    }
    throw error;
  }

  try {
    const service = getServiceClient();

    let body: Record<string, unknown> = {};
    try {
      body = (await req.json()) as Record<string, unknown>;
    } catch {
      throw new CheckoutError('Corpo da requisicao invalido.');
    }

    const action = String(body.action ?? '').trim().toLowerCase();
    if (action === 'verify') {
      return await handleVerify(service, user.id, body);
    }

    return errorResponse(
      'Pagamento disponivel exclusivamente via InfinitePay.',
      410,
    );

    // Legacy Mercado Pago checkout creation below is intentionally disabled.
    const product = String(body.product ?? '').trim();
    const environment = getMercadoPagoEnvironment();
    assertMercadoPagoEnvironment(environment);
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    if (!supabaseUrl) throw new Error('SUPABASE_URL nao configurado.');
    const notificationUrl = buildWebhookUrl(supabaseUrl);

    if (product === 'vip_suppliers') {
      const { data: settings, error: settingsError } = await service
        .from('vip_supplier_settings')
        .select('title, price_cents')
        .limit(1)
        .maybeSingle();
      if (settingsError) throw settingsError;
      const priceCents = Number(settings?.price_cents ?? 0);
      if (!settings || !Number.isFinite(priceCents) || priceCents <= 0) {
        throw new CheckoutError(
          'O acesso a lista VIP esta gratuito ou indisponivel.',
          409,
        );
      }

      const storeId = await resolveStoreId(
        service,
        user.id,
        String(body.store_id ?? '').trim(),
      );
      assertTestStoreConfigured(environment, storeId);

      const { data: approvedPurchase } = await service
        .from('vip_supplier_purchases')
        .select('id')
        .eq('user_id', user.id)
        .eq('provider', 'mercadopago')
        .eq('status', 'approved')
        .eq('environment', environment)
        .limit(1)
        .maybeSingle();
      if (approvedPurchase) {
        throw new CheckoutError('Voce ja tem acesso a lista VIP.', 409);
      }

      const pendingCutoff = new Date(
        Date.now() - PENDING_WINDOW_MS,
      ).toISOString();
      const { data: pendingPurchase } = await service
        .from('vip_supplier_purchases')
        .select('id, amount_cents, raw_payload, environment')
        .eq('user_id', user.id)
        .eq('provider', 'mercadopago')
        .eq('status', 'pending')
        .eq('environment', environment)
        .gte('created_at', pendingCutoff)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      if (
        pendingPurchase &&
        Number(pendingPurchase.amount_cents) === priceCents
      ) {
        const checkoutUrl = pendingUrlFromPayload(
          environment,
          pendingPurchase.raw_payload as Record<string, unknown> | null,
        );
        if (checkoutUrl) {
          return jsonResponse({
            session_id: pendingPurchase.id,
            external_reference: pendingPurchase.id,
            preference_id:
              (pendingPurchase.raw_payload as Record<string, unknown>)?.preference_id ??
              null,
            init_point:
              (pendingPurchase.raw_payload as Record<string, unknown>)?.init_point ??
              null,
            sandbox_init_point:
              (pendingPurchase.raw_payload as Record<string, unknown>)
                ?.sandbox_init_point ?? null,
            environment,
            checkout_url: checkoutUrl,
            reused: true,
          });
        }
      }

      const { count } = await service
        .from('vip_supplier_purchases')
        .select('*', { count: 'exact', head: true })
        .eq('user_id', user.id)
        .neq('status', 'failed')
        .gte('created_at', new Date(Date.now() - RATE_WINDOW_MS).toISOString());
      if ((count ?? 0) >= RATE_LIMIT) {
        throw new CheckoutError(
          'Muitas tentativas de checkout. Aguarde alguns minutos e tente novamente.',
          429,
        );
      }

      const { data: profile } = await service
        .from('profiles')
        .select('name')
        .eq('user_id', user.id)
        .maybeSingle();

      const purchaseId = crypto.randomUUID();

      const { error: purchaseError } = await service
        .from('vip_supplier_purchases')
        .insert({
          id: purchaseId,
          user_id: user.id,
          store_id: storeId,
          amount_cents: priceCents,
          currency: 'BRL',
          status: 'pending',
          provider: 'mercadopago',
          external_reference: purchaseId,
          environment,
        });
      if (purchaseError) throw purchaseError;

      try {
        const preferenceBody = buildPreferenceBody({
          plan: {
            id: 'vip-suppliers',
            name: settings.title || 'Fornecedores VIP',
            description: 'Acesso a Lista VIP de Fornecedores',
            price_cents: priceCents,
          },
          storeId,
          sessionId: purchaseId,
          payerEmail: user.email,
          payerName: profile?.name,
          notificationUrl,
          publicAppUrl: Deno.env.get('PUBLIC_APP_URL'),
          statementDescriptor: Deno.env.get('BRAND_NAME'),
          returnPath: 'fornecedores',
          itemTitle: 'Lista VIP de Fornecedores',
        });

        const preference = await createPreference(preferenceBody);
        const checkoutUrl = resolveCheckoutUrl(
          environment,
          preference.init_point,
          preference.sandbox_init_point,
        );
        if (!checkoutUrl) {
          throw new Error('Mercado Pago nao retornou uma URL de checkout.');
        }

        await service
          .from('vip_supplier_purchases')
          .update({
            preference_id: preference.id,
            raw_payload: {
              preference_id: preference.id,
              init_point: preference.init_point ?? null,
              sandbox_init_point: preference.sandbox_init_point ?? null,
            },
          })
          .eq('id', purchaseId);

        return jsonResponse({
          session_id: purchaseId,
          external_reference: purchaseId,
          preference_id: preference.id,
          init_point: preference.init_point ?? null,
          sandbox_init_point: preference.sandbox_init_point ?? null,
          environment,
          checkout_url: checkoutUrl,
        });
      } catch (error) {
        await service
          .from('vip_supplier_purchases')
          .update({ status: 'failed' })
          .eq('id', purchaseId);
        throw error;
      }
    }

    if (product === 'academy_course') {
      const courseId = String(body.course_id ?? '').trim();
      if (!courseId) throw new CheckoutError('course_id e obrigatorio.');

      const { data: course, error: courseError } = await service
        .from('academy_courses')
        .select(
          'id, title, subtitle, description, price_cents, is_free, status, deleted_at',
        )
        .eq('id', courseId)
        .maybeSingle();
      if (courseError) throw courseError;
      if (!course || course.deleted_at) {
        throw new CheckoutError('Curso nao encontrado.', 404);
      }
      if (course.status !== 'published') {
        throw new CheckoutError('Curso indisponivel.', 409);
      }
      const priceCents = Number(course.price_cents ?? 0);
      if (course.is_free || priceCents <= 0) {
        throw new CheckoutError('Este curso e gratuito.', 409);
      }
      if (!(await userHasActiveSubscription(service, user.id))) {
        throw new CheckoutError(
          'Ative um plano para comprar cursos da Academy.',
          403,
        );
      }

      const storeId = await resolveStoreId(
        service,
        user.id,
        String(body.store_id ?? '').trim(),
      );
      assertTestStoreConfigured(environment, storeId);

      const { data: enrollment } = await service
        .from('academy_enrollments')
        .select('id, status')
        .eq('user_id', user.id)
        .eq('course_id', course.id)
        .maybeSingle();
      if (
        enrollment &&
        ['active', 'completed'].includes(String(enrollment.status))
      ) {
        throw new CheckoutError('Voce ja tem acesso a este curso.', 409);
      }

      const pendingCutoff = new Date(
        Date.now() - PENDING_WINDOW_MS,
      ).toISOString();
      const { data: pendingOrder } = await service
        .from('academy_orders')
        .select('id, amount_cents, checkout_payload')
        .eq('user_id', user.id)
        .eq('course_id', course.id)
        .eq('status', 'pending')
        .eq('provider', 'mercadopago')
        .gte('created_at', pendingCutoff)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      if (pendingOrder && Number(pendingOrder.amount_cents) === priceCents) {
        const payload = (pendingOrder.checkout_payload ?? {}) as Record<
          string,
          unknown
        >;
        const checkoutUrl = pendingUrlFromPayload(environment, payload);
        if (checkoutUrl) {
          return jsonResponse({
            session_id: pendingOrder.id,
            external_reference: pendingOrder.id,
            preference_id: payload.preference_id ?? null,
            init_point: payload.init_point ?? null,
            sandbox_init_point: payload.sandbox_init_point ?? null,
            environment,
            checkout_url: checkoutUrl,
            reused: true,
          });
        }
      }

      const { count } = await service
        .from('academy_orders')
        .select('*', { count: 'exact', head: true })
        .eq('user_id', user.id)
        .eq('provider', 'mercadopago')
        .neq('status', 'failed')
        .gte('created_at', new Date(Date.now() - RATE_WINDOW_MS).toISOString());
      if ((count ?? 0) >= RATE_LIMIT) {
        throw new CheckoutError(
          'Muitas tentativas de checkout. Aguarde alguns minutos e tente novamente.',
          429,
        );
      }

      const { data: profile } = await service
        .from('profiles')
        .select('name')
        .eq('user_id', user.id)
        .maybeSingle();

      const orderId = crypto.randomUUID();

      const { error: orderError } = await service
        .from('academy_orders')
        .insert({
          id: orderId,
          user_id: user.id,
          course_id: course.id,
          amount_cents: priceCents,
          currency: 'BRL',
          status: 'pending',
          payment_mode: 'mercadopago',
          provider: 'mercadopago',
          checkout_payload: {
            environment,
            store_id: storeId,
            course_title: course.title,
          },
        });
      if (orderError) throw orderError;

      try {
        const preferenceBody = buildPreferenceBody({
          plan: {
            id: course.id,
            name: course.title,
            description:
              String(course.subtitle ?? '').trim() ||
              'Acesso ao curso da HALMEX Academy',
            price_cents: priceCents,
          },
          storeId,
          sessionId: orderId,
          payerEmail: user.email,
          payerName: profile?.name,
          notificationUrl,
          publicAppUrl: Deno.env.get('PUBLIC_APP_URL'),
          statementDescriptor: Deno.env.get('BRAND_NAME'),
          returnPath: 'cursos/meus',
          itemTitle: `Curso ${course.title}`,
        });

        const preference = await createPreference(preferenceBody);
        const checkoutUrl = resolveCheckoutUrl(
          environment,
          preference.init_point,
          preference.sandbox_init_point,
        );
        if (!checkoutUrl) {
          throw new Error('Mercado Pago nao retornou uma URL de checkout.');
        }

        await service
          .from('academy_orders')
          .update({
            checkout_payload: {
              environment,
              store_id: storeId,
              course_title: course.title,
              preference_id: preference.id,
              init_point: preference.init_point ?? null,
              sandbox_init_point: preference.sandbox_init_point ?? null,
            },
          })
          .eq('id', orderId);

        return jsonResponse({
          session_id: orderId,
          external_reference: orderId,
          preference_id: preference.id,
          init_point: preference.init_point ?? null,
          sandbox_init_point: preference.sandbox_init_point ?? null,
          environment,
          checkout_url: checkoutUrl,
        });
      } catch (error) {
        await service
          .from('academy_orders')
          .update({ status: 'failed' })
          .eq('id', orderId);
        throw error;
      }
    }

    const planId = String(body.plan_id ?? '').trim();
    if (!planId) throw new CheckoutError('plan_id e obrigatorio.');

    const { data: plan, error: planError } = await service
      .from('plans')
      .select('*')
      .eq('id', planId)
      .maybeSingle();
    if (planError) throw planError;
    if (!plan) throw new CheckoutError('Plano nao encontrado.', 404);
    if (plan.active === false) throw new CheckoutError('Plano inativo.', 409);
    if (plan.checkout_provider !== 'mercadopago') {
      throw new CheckoutError('Plano nao configurado para Mercado Pago.', 409);
    }
    if (!plan.price_cents || Number(plan.price_cents) <= 0) {
      throw new CheckoutError('Plano sem preco valido.', 409);
    }

    const storeId = await resolveStoreId(
      service,
      user.id,
      String(body.store_id ?? '').trim(),
    );
    assertTestStoreConfigured(environment, storeId);

    const pendingCutoff = new Date(Date.now() - PENDING_WINDOW_MS).toISOString();
    const { data: pendingSession } = await service
      .from('checkout_sessions')
      .select('id, provider_preference_id, raw_payload, amount_cents')
      .eq('store_id', storeId)
      .eq('plan_id', plan.id)
      .eq('created_by', user.id)
      .eq('provider', 'mercadopago')
      .eq('status', 'pending')
      .eq('environment', environment)
      .gte('created_at', pendingCutoff)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();
    if (
      pendingSession?.provider_preference_id &&
      Number(pendingSession.amount_cents) === Number(plan.price_cents)
    ) {
      const payload = (pendingSession.raw_payload ?? {}) as Record<
        string,
        unknown
      >;
      const checkoutUrl = pendingUrlFromPayload(environment, payload);
      if (checkoutUrl) {
        return jsonResponse({
          session_id: pendingSession.id,
          external_reference: pendingSession.id,
          preference_id: pendingSession.provider_preference_id,
          init_point: payload.init_point ?? null,
          sandbox_init_point: payload.sandbox_init_point ?? null,
          environment,
          checkout_url: checkoutUrl,
          reused: true,
        });
      }
    }

    const { count } = await service
      .from('checkout_sessions')
      .select('*', { count: 'exact', head: true })
      .eq('store_id', storeId)
      .eq('created_by', user.id)
      .neq('status', 'failed')
      .gte('created_at', new Date(Date.now() - RATE_WINDOW_MS).toISOString());
    if ((count ?? 0) >= RATE_LIMIT) {
      throw new CheckoutError(
        'Muitas tentativas de checkout. Aguarde alguns minutos e tente novamente.',
        429,
      );
    }

    const { data: profile } = await service
      .from('profiles')
      .select('name')
      .eq('user_id', user.id)
      .maybeSingle();

    const sessionId = crypto.randomUUID();

    const { error: sessionError } = await service.from('checkout_sessions').insert({
      id: sessionId,
      store_id: storeId,
      plan_id: plan.id,
      created_by: user.id,
      provider: 'mercadopago',
      external_reference: sessionId,
      amount_cents: Number(plan.price_cents),
      currency: 'BRL',
      environment,
      status: 'created',
      expires_at: new Date(Date.now() + PENDING_WINDOW_MS).toISOString(),
    });
    if (sessionError) throw sessionError;

    try {
      const preferenceBody = buildPreferenceBody({
        plan,
        storeId,
        sessionId,
        payerEmail: user.email,
        payerName: profile?.name,
        notificationUrl,
        publicAppUrl: Deno.env.get('PUBLIC_APP_URL'),
        statementDescriptor: Deno.env.get('BRAND_NAME'),
      });

      const preference = await createPreference(preferenceBody);
      const checkoutUrl = resolveCheckoutUrl(
        environment,
        preference.init_point,
        preference.sandbox_init_point,
      );
      if (!checkoutUrl) {
        throw new Error('Mercado Pago nao retornou uma URL de checkout.');
      }

      await service
        .from('checkout_sessions')
        .update({
          provider_preference_id: preference.id,
          status: 'pending',
          raw_payload: {
            preference_id: preference.id,
            init_point: preference.init_point ?? null,
            sandbox_init_point: preference.sandbox_init_point ?? null,
          },
        })
        .eq('id', sessionId);

      return jsonResponse({
        session_id: sessionId,
        external_reference: sessionId,
        preference_id: preference.id,
        init_point: preference.init_point ?? null,
        sandbox_init_point: preference.sandbox_init_point ?? null,
        environment,
        checkout_url: checkoutUrl,
      });
    } catch (error) {
      await service
        .from('checkout_sessions')
        .update({ status: 'failed' })
        .eq('id', sessionId);
      throw error;
    }
  } catch (error) {
    if (error instanceof CheckoutError) {
      return errorResponse(error.message, error.status);
    }
    console.error('mercadopago-checkout error', error);
    return errorResponse(
      'Nao foi possivel iniciar o checkout do Mercado Pago. Tente novamente.',
      500,
    );
  }
});
