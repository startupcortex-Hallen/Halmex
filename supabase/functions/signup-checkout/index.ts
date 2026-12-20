import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient, getUserClient } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import {
  buildInfinitepayWebhookUrl,
  checkInfinitepayPayment,
  createInfinitepayLink,
  isInfinitepayConfigured,
  isInfinitepayPaymentConfirmed,
  type InfinitepayCustomer,
} from '../_shared/infinitepay.ts';
import {
  assertMercadoPagoEnvironment,
  buildWebhookUrl,
  createPreference,
  getMercadoPagoEnvironment,
  getPayment,
  isApproved,
  isHttpsUrl,
  resolveCheckoutUrl,
  searchPayments,
  statusRank,
  toAmount,
  toCents,
  type MercadoPagoPayment,
} from '../_shared/mercadopago.ts';
import { processMercadoPagoPayment } from '../_shared/payment_processor.ts';
import {
  completePendingSignup,
  maskEmail,
  type PendingSignupRow,
} from '../_shared/signup_processor.ts';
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
const CHECKOUT_IP_RATE_LIMIT = 20;
const TRIAL_EMAIL_RATE_LIMIT = 5;
const TRIAL_IP_RATE_LIMIT = 10;
const GENERIC_EMAIL_CONFLICT =
  'Nao foi possivel criar a conta com este e-mail. Se voce ja tem conta, entre ou recupere a senha.';

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index++) {
    diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  }
  return diff === 0;
}

function randomToken(): string {
  const bytes = new Uint8Array(32);
  crypto.getRandomValues(bytes);
  return Array.from(bytes)
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

function clientIp(req: Request): string {
  const forwarded = (req.headers.get('x-forwarded-for') ?? '').split(',')[0].trim();
  return (
    forwarded ||
    (req.headers.get('cf-connecting-ip') ?? '').trim() ||
    (req.headers.get('x-real-ip') ?? '').trim() ||
    'unknown'
  );
}

async function consumeRateLimit(
  service: SupabaseClient,
  key: string,
  limit: number,
  windowMs: number,
): Promise<void> {
  const now = Date.now();
  const windowStart = new Date(now - (now % windowMs)).toISOString();
  const { data: existing, error } = await service
    .from('rate_limits')
    .select('count')
    .eq('key', key)
    .eq('window_start', windowStart)
    .maybeSingle();
  if (error) throw error;
  const count = Number(existing?.count ?? 0) + 1;
  if (count > limit) {
    throw new CheckoutError(
      'Muitas tentativas. Aguarde alguns minutos e tente novamente.',
      429,
    );
  }
  const { error: upsertError } = await service
    .from('rate_limits')
    .upsert(
      { key, window_start: windowStart, count },
      { onConflict: 'key,window_start' },
    );
  if (upsertError) throw upsertError;
}

function readEnv(name: string): string {
  try {
    return (Deno.env.get(name) ?? '').trim();
  } catch {
    return '';
  }
}

function errorMessage(error: unknown): string {
  if (error instanceof Error) return error.message;
  if (error && typeof error === 'object' && 'message' in error) {
    return String((error as { message?: unknown }).message ?? '');
  }
  return String(error);
}

function normalizeEmail(value: string): string {
  return value.trim().toLowerCase();
}

function isValidEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function normalizePhone(value: string): string | null {
  const digits = value.replace(/\D/g, '');
  if (digits.length < 10) return null;
  if (digits.startsWith('55') && digits.length >= 12) return `+${digits}`;
  return `+55${digits}`;
}

function publicAppUrl(): string {
  const value = readEnv('PUBLIC_APP_URL');
  if (!value || !isHttpsUrl(value)) return '';
  return value.replace(/\/+$/, '');
}

async function optionalUser(req: Request) {
  const authorization = req.headers.get('Authorization');
  if (!authorization) return null;
  try {
    const client = getUserClient(req);
    const { data, error } = await client.auth.getUser();
    if (error || !data.user) return null;
    return data.user;
  } catch {
    return null;
  }
}

async function resolveStoreId(
  service: SupabaseClient,
  userId: string,
): Promise<string | null> {
  const { data: member, error: memberError } = await service
    .from('store_members')
    .select('store_id')
    .eq('user_id', userId)
    .order('created_at', { ascending: true })
    .limit(1)
    .maybeSingle();
  if (memberError) throw memberError;
  if (member?.store_id) return String(member.store_id);

  const { data: store, error: storeError } = await service
    .from('stores')
    .select('id')
    .eq('owner_id', userId)
    .is('deleted_at', null)
    .order('created_at', { ascending: true })
    .limit(1)
    .maybeSingle();
  if (storeError) throw storeError;
  return store?.id ? String(store.id) : null;
}

function pendingToResponse(pending: PendingSignupRow, reused: boolean) {
  const raw: Record<string, unknown> =
    pending.raw_payload && typeof pending.raw_payload === 'object'
      ? pending.raw_payload
      : {};
  return {
    ok: true,
    order_nsu: pending.order_nsu,
    provider: pending.provider,
    purchase_type: pending.purchase_type,
    checkout_url: pending.checkout_url,
    init_point: raw.init_point ?? null,
    sandbox_init_point: raw.sandbox_init_point ?? null,
    preference_id: pending.provider_preference_id ?? null,
    environment: pending.environment ?? 'production',
    amount_cents: pending.amount_cents,
    currency: pending.currency,
    expires_at: pending.expires_at,
    password_token: pending.password_token ?? null,
    reused,
  };
}

function verifyPayload(
  pending: PendingSignupRow,
  extra: Record<string, unknown> = {},
) {
  const status = String(pending.status ?? 'pending');
  return {
    ok: true,
    found: true,
    order_nsu: pending.order_nsu,
    provider: pending.provider,
    purchase_type: pending.purchase_type,
    status,
    approved: status === 'completed' || status === 'paid',
    completed: status === 'completed',
    email_masked: maskEmail(pending.email),
    provider_payment_id: pending.provider_payment_id,
    amount_cents: pending.amount_cents,
    expires_at: pending.expires_at,
    password_set: Boolean(pending.password_set_at),
    ...extra,
  };
}

async function handleCreate(
  service: SupabaseClient,
  req: Request,
  body: Record<string, unknown>,
) {
  const authUser = await optionalUser(req);
  const providerRaw = String(body.provider ?? 'infinitepay').trim().toLowerCase();
  if (providerRaw !== 'infinitepay') {
    throw new CheckoutError(
      'Pagamento disponivel exclusivamente via InfinitePay.',
      410,
    );
  }
  const provider =
    providerRaw === 'mercadopago'
      ? 'mercadopago'
      : providerRaw === 'infinitepay'
        ? 'infinitepay'
        : null;
  if (!provider) throw new CheckoutError('Provedor de pagamento invalido.');

  const courseId = String(body.course_id ?? '').trim();
  const product = String(body.product ?? '').trim().toLowerCase();
  const purchaseType: 'signup' | 'renewal' | 'course' | 'suppliers' =
    product === 'vip_suppliers'
      ? 'suppliers'
      : courseId
        ? 'course'
        : authUser
          ? 'renewal'
          : 'signup';

  if (provider === 'mercadopago' && purchaseType !== 'signup') {
    if (purchaseType === 'course') {
      throw new CheckoutError(
        'Use o checkout do Mercado Pago na tela do curso.',
        400,
      );
    }
    throw new CheckoutError(
      'Use o botao do Mercado Pago na tela de assinatura.',
      400,
    );
  }
  if (provider === 'infinitepay' && !isInfinitepayConfigured()) {
    throw new CheckoutError(
      'Pagamento com InfinitePay ainda nao configurado.',
      409,
    );
  }

  const supabaseUrl = readEnv('SUPABASE_URL');
  if (!supabaseUrl) throw new CheckoutError('SUPABASE_URL nao configurado.', 500);

  const appUrl = publicAppUrl();
  let environment = 'production';
  let notificationUrl = '';
  if (provider === 'mercadopago') {
    const env = getMercadoPagoEnvironment();
    try {
      assertMercadoPagoEnvironment(env);
    } catch {
      throw new CheckoutError(
        'Mercado Pago indisponivel no momento. Tente o InfinitePay.',
        503,
      );
    }
    environment = env;
    if (!readEnv('MERCADOPAGO_ACCESS_TOKEN')) {
      throw new CheckoutError(
        'Pagamento com Mercado Pago ainda nao configurado.',
        409,
      );
    }
    notificationUrl = buildWebhookUrl(supabaseUrl);
  }

  let email = '';
  let storeName = '';
  let customerName = '';
  let phone = '';
  let signupPassword = '';
  let signupPasswordToken: string | null = null;
  let preCreatedUserId: string | null = null;
  let storeId: string | null = null;
  let planId: string | null = null;
  let planSlugValue = '';
  let planName = '';
  let planDescription = '';
  let courseTitle = '';
  let amountCents = 0;

  if (purchaseType === 'signup') {
    storeName = String(body.store_name ?? '').trim();
    email = normalizeEmail(String(body.email ?? ''));
    customerName = String(body.customer_name ?? '').trim();
    phone = String(body.phone ?? '').trim();
    if (storeName.length < 2) {
      throw new CheckoutError('Informe o nome da loja.');
    }
    if (storeName.length > 80) {
      throw new CheckoutError('O nome da loja deve ter ate 80 caracteres.');
    }
    if (!isValidEmail(email)) {
      throw new CheckoutError('Informe um e-mail valido.');
    }

    const { data: existingProfile, error: profileError } = await service
      .from('profiles')
      .select('user_id')
      .ilike('email', email)
      .limit(1)
      .maybeSingle();
    if (profileError) throw profileError;
    if (existingProfile?.user_id) {
      throw new CheckoutError(GENERIC_EMAIL_CONFLICT, 409);
    }
    signupPassword = String(body.password ?? '');
    if (signupPassword) {
      if (signupPassword.length < 6) {
        throw new CheckoutError(
          'A senha precisa ter pelo menos 6 caracteres.',
        );
      }
      if (signupPassword.length > 200) {
        throw new CheckoutError('A senha e muito longa.');
      }
    }
    // Clientes novos declaram suporte ao token; somente eles recebem o segredo.
    // Pedidos criados por clientes antigos ficam sem token (fluxo legado),
    // sujeito a janela de graca configuravel no set_password.
    if (body.password_token_supported === true) {
      signupPasswordToken = randomToken();
    }

    const planSlug = String(body.plan_slug ?? '').trim();
    if (!planSlug) throw new CheckoutError('Escolha um plano.');
    const { data: planRow, error: planError } = await service
      .from('plans')
      .select('id, slug, name, description, price_cents, active')
      .eq('slug', planSlug)
      .maybeSingle();
    if (planError) throw planError;
    if (!planRow || planRow.active !== true) {
      throw new CheckoutError('Plano indisponivel.', 404);
    }
    amountCents = Number(planRow.price_cents ?? 0);
    if (!Number.isFinite(amountCents) || amountCents < 100) {
      throw new CheckoutError(
        'Este plano nao esta disponivel para pagamento.',
        409,
      );
    }
    planId = String(planRow.id);
    planSlugValue = String(planRow.slug);
    planName = String(planRow.name);
    planDescription = String(planRow.description ?? '');
  } else if (purchaseType === 'renewal') {
    if (!authUser) throw new CheckoutError('Entre novamente para pagar.', 401);
    email = normalizeEmail(authUser.email ?? '');
    if (!isValidEmail(email)) {
      throw new CheckoutError(
        'Sua conta nao tem um e-mail valido para pagamento.',
        409,
      );
    }
    storeId = await resolveStoreId(service, authUser.id);
    const { data: profile } = await service
      .from('profiles')
      .select('name, phone')
      .eq('user_id', authUser.id)
      .maybeSingle();
    customerName = String(
      profile?.name ?? authUser.user_metadata?.name ?? '',
    ).trim();
    phone = String(profile?.phone ?? '').trim();
    if (!storeId) {
      storeName = customerName || 'Minha loja';
    }

    const planSlug = String(body.plan_slug ?? '').trim();
    if (!planSlug) throw new CheckoutError('Escolha um plano.');
    const { data: planRow, error: planError } = await service
      .from('plans')
      .select('id, slug, name, description, price_cents, active')
      .eq('slug', planSlug)
      .maybeSingle();
    if (planError) throw planError;
    if (!planRow || planRow.active !== true) {
      throw new CheckoutError('Plano indisponivel.', 404);
    }
    amountCents = Number(planRow.price_cents ?? 0);
    if (!Number.isFinite(amountCents) || amountCents < 100) {
      throw new CheckoutError(
        'Este plano nao esta disponivel para pagamento.',
        409,
      );
    }
    planId = String(planRow.id);
    planSlugValue = String(planRow.slug);
    planName = String(planRow.name);
    planDescription = String(planRow.description ?? '');
  } else if (purchaseType === 'suppliers') {
    if (!authUser) {
      throw new CheckoutError(
        'Entre novamente para comprar a Lista de Fornecedores.',
        401,
      );
    }
    email = normalizeEmail(authUser.email ?? '');
    if (!isValidEmail(email)) {
      throw new CheckoutError(
        'Sua conta nao tem um e-mail valido para pagamento.',
        409,
      );
    }
    storeId = await resolveStoreId(service, authUser.id);
    const { data: profile } = await service
      .from('profiles')
      .select('name, phone')
      .eq('user_id', authUser.id)
      .maybeSingle();
    customerName = String(
      profile?.name ?? authUser.user_metadata?.name ?? '',
    ).trim();
    phone = String(profile?.phone ?? '').trim();

    const { data: existingPurchase, error: existingPurchaseError } =
      await service
        .from('vip_supplier_purchases')
        .select('id')
        .eq('user_id', authUser.id)
        .eq('status', 'approved')
        .limit(1)
        .maybeSingle();
    if (existingPurchaseError) throw existingPurchaseError;
    if (existingPurchase?.id) {
      throw new CheckoutError(
        'Voce ja tem acesso a Lista de Fornecedores.',
        409,
      );
    }

    const { data: settings, error: settingsError } = await service
      .from('vip_supplier_settings')
      .select('price_cents')
      .limit(1)
      .maybeSingle();
    if (settingsError) throw settingsError;
    amountCents = Number(settings?.price_cents ?? 0);
    if (!Number.isFinite(amountCents) || amountCents <= 0) {
      throw new CheckoutError(
        'A Lista de Fornecedores ja esta gratuita para sua conta.',
        409,
      );
    }
    if (amountCents < 100) {
      throw new CheckoutError(
        'Este produto nao esta disponivel para pagamento.',
        409,
      );
    }
    planSlugValue = 'vip_suppliers';
    planName = 'Lista de Fornecedores';
    planDescription = 'Acesso a Lista VIP de Fornecedores HALMEX.';
  } else {
    if (!authUser) {
      throw new CheckoutError('Entre novamente para comprar este curso.', 401);
    }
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
    amountCents = Number(course.price_cents ?? 0);
    if (course.is_free || amountCents <= 0) {
      throw new CheckoutError('Este curso e gratuito.', 409);
    }
    if (!(await userHasActiveSubscription(service, authUser.id))) {
      throw new CheckoutError(
        'Ative um plano para comprar cursos da Academy.',
        403,
      );
    }

    const { data: enrollment, error: enrollmentError } = await service
      .from('academy_enrollments')
      .select('id, status')
      .eq('user_id', authUser.id)
      .eq('course_id', course.id)
      .maybeSingle();
    if (enrollmentError) throw enrollmentError;
    if (
      enrollment &&
      ['active', 'completed'].includes(String(enrollment.status))
    ) {
      throw new CheckoutError('Voce ja tem acesso a este curso.', 409);
    }

    email = normalizeEmail(authUser.email ?? '');
    storeId = await resolveStoreId(service, authUser.id);
    const { data: profile } = await service
      .from('profiles')
      .select('name, phone')
      .eq('user_id', authUser.id)
      .maybeSingle();
    customerName = String(
      profile?.name ?? authUser.user_metadata?.name ?? '',
    ).trim();
    phone = String(profile?.phone ?? '').trim();
    courseTitle = String(course.title ?? 'Curso');
  }

  await consumeRateLimit(
    service,
    `checkout_ip:${clientIp(req)}`,
    CHECKOUT_IP_RATE_LIMIT,
    RATE_WINDOW_MS,
  );

  const since = new Date(Date.now() - RATE_WINDOW_MS).toISOString();
  let rateQuery = service
    .from('pending_signups')
    .select('id', { count: 'exact', head: true })
    .gte('created_at', since);
  rateQuery = authUser
    ? rateQuery.eq('user_id', authUser.id)
    : rateQuery.ilike('email', email);
  const { count } = await rateQuery;
  if ((count ?? 0) >= RATE_LIMIT) {
    throw new CheckoutError(
      'Muitas tentativas de pagamento. Aguarde alguns minutos.',
      429,
    );
  }

  let reuseQuery = service
    .from('pending_signups')
    .select('*')
    .eq('provider', provider)
    .eq('purchase_type', purchaseType)
    .eq('email', email)
    .eq('amount_cents', amountCents)
    .eq('status', 'pending')
    .gt('expires_at', new Date().toISOString())
    .not('checkout_url', 'is', null)
    .order('created_at', { ascending: false })
    .limit(1);
  if (purchaseType === 'course') {
    reuseQuery = reuseQuery
      .eq('course_id', courseId)
      .eq('user_id', authUser!.id);
  } else if (purchaseType === 'renewal') {
    reuseQuery = reuseQuery
      .eq('user_id', authUser!.id)
      .eq('plan_slug', planSlugValue);
  } else if (purchaseType === 'suppliers') {
    reuseQuery = reuseQuery.eq('user_id', authUser!.id);
  } else {
    reuseQuery = reuseQuery
      .eq('plan_slug', planSlugValue)
      .is('user_id', null);
  }
  const { data: reusable } = await reuseQuery.maybeSingle();
  if (reusable) {
    return jsonResponse(
      pendingToResponse(reusable as PendingSignupRow, true),
    );
  }

  if (purchaseType === 'signup' && signupPassword) {
    const { data: createdAuth, error: createAuthError } =
      await service.auth.admin.createUser({
        email,
        password: signupPassword,
        email_confirm: true,
        user_metadata: { name: customerName || storeName || email },
      });
    if (createAuthError || !createdAuth?.user?.id) {
      const message = createAuthError?.message ?? 'create user failed';
      if (/already|registered|exists/i.test(message)) {
        throw new CheckoutError(GENERIC_EMAIL_CONFLICT, 409);
      }
      throw new Error(`Falha ao criar conta: ${message}`);
    }
    preCreatedUserId = createdAuth.user.id;
  }

  const orderNsu = `halmex-${crypto.randomUUID()}`;
  const expiresAt = new Date(Date.now() + PENDING_WINDOW_MS).toISOString();

  const { data: inserted, error: insertError } = await service
    .from('pending_signups')
    .insert({
      order_nsu: orderNsu,
      provider,
      purchase_type: purchaseType,
      email,
      store_name: purchaseType === 'signup' || !storeId ? storeName : '',
      customer_name: customerName || null,
      phone: phone || null,
      plan_id: planId,
      plan_slug: planSlugValue,
      course_id: purchaseType === 'course' ? courseId : null,
      amount_cents: amountCents,
      currency: 'BRL',
      status: 'pending',
      environment,
      expires_at: expiresAt,
      user_id: preCreatedUserId ?? authUser?.id ?? null,
      store_id: purchaseType === 'signup' ? null : storeId,
      password_set_at: preCreatedUserId ? new Date().toISOString() : null,
      password_token: signupPasswordToken,
      raw_payload: {},
    })
    .select('*')
    .single();
  if (insertError) {
    if (preCreatedUserId) {
      try {
        await service.auth.admin.deleteUser(preCreatedUserId);
      } catch (cleanupError) {
        console.error(
          'signup-checkout cleanup auth user after insert error',
          errorMessage(cleanupError),
        );
      }
    }
    throw insertError;
  }
  const pending = inserted as PendingSignupRow;

  try {
    if (provider === 'infinitepay') {
      const description =
        purchaseType === 'course'
          ? `Curso ${courseTitle}`
          : purchaseType === 'suppliers'
            ? 'Lista de Fornecedores HALMEX'
            : `Plano ${planName}`;
      const customer: InfinitepayCustomer = {
        name: (customerName || storeName || email).slice(0, 120),
        email,
      };
      const phoneNumber = normalizePhone(phone);
      if (phoneNumber) customer.phone_number = phoneNumber;

      const linkBase = {
        orderNsu,
        amountCents,
        description,
        redirectUrl: appUrl ? `${appUrl}/signup-return.html` : null,
        webhookUrl: buildInfinitepayWebhookUrl(supabaseUrl),
        validUntil: expiresAt,
        singlePayment: true,
        requireDeliveryAddress: false,
        pixDiscountPercent: Number(
          readEnv('HALMEX_INFINITEPAY_PIX_DISCOUNT_PERCENT') || '0',
        ),
      };
      let result;
      try {
        result = await createInfinitepayLink({ ...linkBase, customer });
      } catch (error) {
        if (!/Invalid checkout link params/i.test(errorMessage(error))) {
          throw error;
        }
        console.warn(
          'signup-checkout retrying InfinitePay link without customer data',
        );
        result = await createInfinitepayLink(linkBase);
      }

      const { data: updated, error: updateError } = await service
        .from('pending_signups')
        .update({
          checkout_url: result.checkoutUrl,
          raw_payload: { provider_response: result.raw },
        })
        .eq('id', pending.id)
        .select('*')
        .single();
      if (updateError) throw updateError;
      return jsonResponse(
        pendingToResponse(updated as PendingSignupRow, false),
      );
    }

    const brand = readEnv('BRAND_NAME') || 'HALMEX';
    const description =
      planDescription.trim().slice(0, 240) || `Acesso ao plano ${planName}`;
    const preferenceBody: Record<string, unknown> = {
      items: [
        {
          id: planId,
          title: `Plano ${planName}`,
          description,
          category_id: 'services',
          quantity: 1,
          currency_id: 'BRL',
          unit_price: toAmount(amountCents),
        },
      ],
      payer: {
        email,
        name: customerName.trim() ? customerName.trim().slice(0, 120) : undefined,
      },
      external_reference: orderNsu,
      notification_url: notificationUrl,
      statement_descriptor: brand.toUpperCase().slice(0, 22),
      metadata: {
        order_nsu: orderNsu,
        pending_signup_id: pending.id,
        plan_id: planId,
        plan_slug: planSlugValue,
        purchase_type: purchaseType,
      },
      payment_methods: { installments: 12 },
    };
    if (appUrl) {
      const base = `${appUrl}/signup-return.html?provider=mercadopago`;
      preferenceBody.back_urls = {
        success: `${base}&status=success`,
        failure: `${base}&status=failure`,
        pending: `${base}&status=pending`,
      };
      preferenceBody.auto_return = 'approved';
    }

    const preference = await createPreference(preferenceBody);
    const checkoutUrl = resolveCheckoutUrl(
      environment,
      preference.init_point,
      preference.sandbox_init_point,
    );
    if (!checkoutUrl) {
      throw new Error('Mercado Pago nao retornou uma URL de checkout.');
    }

    const { data: updated, error: updateError } = await service
      .from('pending_signups')
      .update({
        checkout_url: checkoutUrl,
        provider_preference_id: preference.id,
        raw_payload: {
          preference_id: preference.id,
          init_point: preference.init_point ?? null,
          sandbox_init_point: preference.sandbox_init_point ?? null,
        },
      })
      .eq('id', pending.id)
      .select('*')
      .single();
    if (updateError) throw updateError;
    return jsonResponse(pendingToResponse(updated as PendingSignupRow, false));
  } catch (error) {
    const message = errorMessage(error).slice(0, 500);
    console.error('signup-checkout provider create error', message);
    try {
      await service
        .from('pending_signups')
        .update({ status: 'failed', last_error: message })
        .eq('id', pending.id);
    } catch (updateError) {
      console.error('signup-checkout mark failed error', errorMessage(updateError));
    }
    if (preCreatedUserId) {
      try {
        await service.auth.admin.deleteUser(preCreatedUserId);
      } catch (cleanupError) {
        console.error(
          'signup-checkout cleanup auth user after provider error',
          errorMessage(cleanupError),
        );
      }
    }
    if (/Invalid checkout link params/i.test(message)) {
      throw new CheckoutError(
        'Nao foi possivel validar os dados do pagamento. Confira o nome da loja e o e-mail e tente novamente.',
        422,
      );
    }
    throw new CheckoutError(
      'Nao foi possivel gerar o link de pagamento. Tente novamente.',
      502,
    );
  }
}

async function loadPendingByOrder(
  service: SupabaseClient,
  orderNsu: string,
): Promise<PendingSignupRow | null> {
  const { data, error } = await service
    .from('pending_signups')
    .select('*')
    .eq('order_nsu', orderNsu)
    .maybeSingle();
  if (error) throw error;
  return (data as PendingSignupRow | null) ?? null;
}

async function handleVerify(
  service: SupabaseClient,
  body: Record<string, unknown>,
) {
  const orderNsu = String(body.order_nsu ?? '').trim();
  if (!orderNsu) throw new CheckoutError('order_nsu obrigatorio.');

  const pending = await loadPendingByOrder(service, orderNsu);
  if (!pending) {
    throw new CheckoutError('Pedido de pagamento nao encontrado.', 404);
  }

  if (
    pending.status === 'completed' ||
    pending.status === 'refunded' ||
    pending.status === 'failed' ||
    pending.status === 'canceled'
  ) {
    return jsonResponse(verifyPayload(pending));
  }

  if (pending.provider === 'infinitepay') {
    const transactionNsu = String(body.transaction_nsu ?? '').trim();
    const slug = String(body.slug ?? '').trim();
    if (transactionNsu && slug) {
      try {
        const check = await checkInfinitepayPayment({
          orderNsu,
          transactionNsu,
          slug,
        });
        if (check.success && check.paid) {
          if (
            !isInfinitepayPaymentConfirmed(
              check,
              Number(pending.amount_cents),
            )
          ) {
            console.error('signup-checkout verify amount mismatch', {
              order_nsu: orderNsu,
            });
            throw new CheckoutError(
              'O valor pago nao confere com o pedido.',
              409,
            );
          }
          const result = await completePendingSignup(service, {
            orderNsu,
            provider: 'infinitepay',
            providerPaymentId: transactionNsu,
            paymentStatus: 'paid',
            amountCents: check.amountCents,
            paidAmountCents: check.paidAmountCents,
            invoiceSlug: slug,
            captureMethod: check.captureMethod,
            environment: 'production',
            livemode: true,
            rawPayload: { source: 'verify', payment_check: check.raw },
            paidAt: new Date().toISOString(),
          });
          const refreshed = await loadPendingByOrder(service, orderNsu);
          return jsonResponse(
            verifyPayload(refreshed ?? pending, {
              email_sent: result.emailSent,
              ignored: result.ignored ?? null,
            }),
          );
        }
      } catch (error) {
        if (error instanceof CheckoutError) throw error;
        console.error(
          'signup-checkout infinitepay verify error',
          errorMessage(error),
        );
      }
    }
    return jsonResponse(verifyPayload(pending));
  }

  const environment = getMercadoPagoEnvironment();
  let payments: MercadoPagoPayment[] = [];
  try {
    const search = await searchPayments({
      externalReference: orderNsu,
      limit: 50,
    });
    payments = search.results ?? [];
  } catch (error) {
    console.error('signup-checkout mp verify search error', errorMessage(error));
    return jsonResponse(verifyPayload(pending));
  }

  let best: Awaited<ReturnType<typeof processMercadoPagoPayment>> | null = null;
  for (const payment of payments) {
    try {
      const result = await processMercadoPagoPayment(service, payment, {
        environment,
      });
      if (!result.ok) continue;
      if (
        !best ||
        statusRank(result.effectiveStatus) > statusRank(best.effectiveStatus)
      ) {
        best = result;
      }
    } catch (error) {
      console.error(
        'signup-checkout mp verify process error',
        errorMessage(error),
      );
    }
  }

  const refreshed = await loadPendingByOrder(service, orderNsu);
  return jsonResponse(
    verifyPayload(refreshed ?? pending, {
      provider_status: best?.effectiveStatus ?? null,
      ignored: best?.ignored ?? null,
    }),
  );
}

async function handleStartTrial(
  service: SupabaseClient,
  body: Record<string, unknown>,
  req: Request,
) {
  const storeName = String(body.store_name ?? '').trim();
  const email = normalizeEmail(String(body.email ?? ''));
  const password = String(body.password ?? '');

  if (storeName.length < 2) {
    throw new CheckoutError('Informe o nome da loja.');
  }
  if (storeName.length > 80) {
    throw new CheckoutError('O nome da loja deve ter ate 80 caracteres.');
  }
  if (!isValidEmail(email)) {
    throw new CheckoutError('Informe um e-mail valido.');
  }
  if (password.length < 6) {
    throw new CheckoutError('A senha precisa ter pelo menos 6 caracteres.');
  }
  if (password.length > 200) {
    throw new CheckoutError('A senha e muito longa.');
  }

  await consumeRateLimit(
    service,
    `trial:${email}`,
    TRIAL_EMAIL_RATE_LIMIT,
    RATE_WINDOW_MS,
  );
  await consumeRateLimit(
    service,
    `trial_ip:${clientIp(req)}`,
    TRIAL_IP_RATE_LIMIT,
    RATE_WINDOW_MS,
  );

  const { data: existingProfile, error: profileError } = await service
    .from('profiles')
    .select('user_id')
    .ilike('email', email)
    .limit(1)
    .maybeSingle();
  if (profileError) throw profileError;
  if (existingProfile?.user_id) {
    throw new CheckoutError(GENERIC_EMAIL_CONFLICT, 409);
  }

  const { data: createdAuth, error: createAuthError } =
    await service.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { name: storeName },
    });
  if (createAuthError || !createdAuth?.user?.id) {
    const message = createAuthError?.message ?? 'create user failed';
    if (/already|registered|exists/i.test(message)) {
      throw new CheckoutError(GENERIC_EMAIL_CONFLICT, 409);
    }
    throw new Error(`Falha ao criar conta: ${message}`);
  }

  const userId = createdAuth.user.id;
  try {
    const { data: provisioned, error: provisionError } = await service.rpc(
      'provision_trial_signup',
      {
        p_user_id: userId,
        p_store_name: storeName,
      },
    );
    if (provisionError) throw provisionError;
    const record =
      provisioned && typeof provisioned === 'object'
        ? (provisioned as Record<string, unknown>)
        : {};
    return jsonResponse({
      ok: true,
      email,
      store_id: record.store_id ?? null,
      subscription_id: record.subscription_id ?? null,
      trial_ends_at: record.trial_ends_at ?? null,
    });
  } catch (error) {
    try {
      await service.auth.admin.deleteUser(userId);
    } catch (cleanupError) {
      console.error(
        'signup-checkout cleanup trial user error',
        errorMessage(cleanupError),
      );
    }
    const message = errorMessage(error);
    if (/trial_already_used/i.test(message)) {
      throw new CheckoutError('Este e-mail ja usou o teste gratis.', 409);
    }
    console.error('signup-checkout trial provision error', message);
    throw new CheckoutError(
      'Nao foi possivel iniciar o teste gratis. Tente novamente.',
      502,
    );
  }
}

async function handleSetPassword(
  service: SupabaseClient,
  body: Record<string, unknown>,
) {
  const orderNsu = String(body.order_nsu ?? '').trim();
  const password = String(body.password ?? '');
  const passwordToken = String(body.password_token ?? '').trim();
  if (!orderNsu) throw new CheckoutError('order_nsu obrigatorio.');
  if (password.length < 6) {
    throw new CheckoutError('A senha precisa ter pelo menos 6 caracteres.');
  }
  if (password.length > 200) {
    throw new CheckoutError('A senha e muito longa.');
  }

  const pending = await loadPendingByOrder(service, orderNsu);
  if (!pending) {
    throw new CheckoutError('Pedido de pagamento nao encontrado.', 404);
  }
  if (pending.status !== 'completed' || !pending.user_id) {
    throw new CheckoutError('O pagamento ainda nao foi confirmado.', 409);
  }
  if (pending.password_set_at) {
    throw new CheckoutError(
      'A senha desta conta ja foi definida. Use "Esqueci minha senha" para alterar.',
      409,
    );
  }
  if (!pending.provider_payment_id) {
    throw new CheckoutError(
      'Pagamento sem identificador para confirmacao.',
      409,
    );
  }
  if (pending.password_token) {
    // Pedido com token: exigencia estrita, sem janela de graca e sem fallback.
    if (!passwordToken || !timingSafeEqual(passwordToken, pending.password_token)) {
      throw new CheckoutError(
        'Token de seguranca invalido. Reabra o link de confirmacao do pagamento.',
        403,
      );
    }
  } else {
    // Pedido legado (cliente antigo, sem declarar suporte ao token): aceito
    // durante a janela de graca; depois do corte, exige recuperacao de senha.
    const enforceAfterRaw = readEnv('SIGNUP_PASSWORD_TOKEN_ENFORCE_AFTER');
    const enforceAfter = enforceAfterRaw ? Date.parse(enforceAfterRaw) : NaN;
    if (Number.isFinite(enforceAfter) && Date.now() > enforceAfter) {
      throw new CheckoutError(
        'Atualize o aplicativo para definir a senha. Se precisar, use "Esqueci minha senha" com o seu e-mail.',
        403,
      );
    }
  }

  if (pending.provider === 'infinitepay') {
    if (!pending.invoice_slug) {
      throw new CheckoutError('Pagamento sem fatura para confirmacao.', 409);
    }
    const check = await checkInfinitepayPayment({
      orderNsu,
      transactionNsu: pending.provider_payment_id,
      slug: pending.invoice_slug,
    });
    if (
      !isInfinitepayPaymentConfirmed(check, Number(pending.amount_cents))
    ) {
      throw new CheckoutError(
        'Nao foi possivel confirmar o pagamento na InfinitePay.',
        409,
      );
    }
  } else {
    let payment;
    try {
      payment = await getPayment(pending.provider_payment_id);
    } catch {
      throw new CheckoutError(
        'Nao foi possivel confirmar o pagamento no Mercado Pago.',
        409,
      );
    }
    const amount = toCents(payment.transaction_amount);
    if (
      !isApproved(String(payment.status ?? '')) ||
      String(payment.external_reference ?? '') !== orderNsu ||
      amount < Number(pending.amount_cents)
    ) {
      throw new CheckoutError(
        'Nao foi possivel confirmar o pagamento no Mercado Pago.',
        409,
      );
    }
  }

  // Reserva atomica do direito de definir a senha (evita corrida entre duas
  // requisicoes simultaneas com o mesmo order_nsu/token).
  const { data: claimed, error: claimError } = await service
    .from('pending_signups')
    .update({ password_set_at: new Date().toISOString() })
    .eq('id', pending.id)
    .is('password_set_at', null)
    .select('id')
    .maybeSingle();
  if (claimError) throw claimError;
  if (!claimed) {
    throw new CheckoutError(
      'A senha desta conta ja foi definida. Use "Esqueci minha senha" para alterar.',
      409,
    );
  }

  const { error: passwordError } = await service.auth.admin.updateUserById(
    pending.user_id,
    { password },
  );
  if (passwordError) {
    try {
      await service
        .from('pending_signups')
        .update({ password_set_at: null })
        .eq('id', pending.id);
    } catch (rollbackError) {
      console.error(
        'signup-checkout password claim rollback error',
        errorMessage(rollbackError),
      );
    }
    throw new Error(`Falha ao definir senha: ${passwordError.message}`);
  }

  return jsonResponse({
    ok: true,
    order_nsu: orderNsu,
    email: pending.email,
    purchase_type: pending.purchase_type,
  });
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    let body: Record<string, unknown> = {};
    try {
      const parsed = await req.json();
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        throw new Error('invalid_body');
      }
      body = parsed as Record<string, unknown>;
    } catch {
      throw new CheckoutError('Corpo da requisicao invalido.');
    }

    const service = getServiceClient();
    const action = String(body.action ?? '').trim().toLowerCase();
    if (action === 'verify') return await handleVerify(service, body);
    if (action === 'start_trial') {
      return await handleStartTrial(service, body, req);
    }
    if (action === 'set_password') {
      return await handleSetPassword(service, body);
    }
    if (action === 'create' || action === '') {
      return await handleCreate(service, req, body);
    }
    throw new CheckoutError('Acao invalida.');
  } catch (error) {
    if (error instanceof CheckoutError) {
      return errorResponse(error.message, error.status);
    }
    console.error('signup-checkout error', errorMessage(error));
    return errorResponse(
      'Falha ao processar o pagamento. Tente novamente.',
      500,
    );
  }
});
