import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { addMonths } from './mercadopago.ts';

type JsonRecord = Record<string, unknown>;

export interface PendingSignupRow {
  id: string;
  order_nsu: string;
  provider: string;
  purchase_type: string;
  email: string;
  store_name: string | null;
  customer_name: string | null;
  phone: string | null;
  plan_id: string | null;
  plan_slug: string | null;
  course_id: string | null;
  amount_cents: number;
  currency: string;
  status: string;
  checkout_url: string | null;
  provider_preference_id: string | null;
  provider_payment_id: string | null;
  invoice_slug: string | null;
  capture_method: string | null;
  environment: string | null;
  paid_amount_cents: number | null;
  paid_at: string | null;
  expires_at: string | null;
  user_id: string | null;
  store_id: string | null;
  subscription_id: string | null;
  order_id: string | null;
  provisioning_attempts: number | null;
  last_error: string | null;
  raw_payload: JsonRecord | null;
  completed_at: string | null;
  password_set_at: string | null;
  password_token: string | null;
  created_at: string | null;
}

export interface CompleteOrderInput {
  orderNsu: string;
  provider: 'infinitepay' | 'mercadopago';
  providerPaymentId: string;
  paymentStatus: 'paid' | 'refunded' | 'canceled' | 'failed' | 'pending';
  amountCents: number;
  paidAmountCents?: number | null;
  invoiceSlug?: string | null;
  captureMethod?: string | null;
  environment?: string | null;
  livemode?: boolean | null;
  rawPayload?: unknown;
  paidAt?: string | null;
}

export interface CompleteOrderResult {
  ok: boolean;
  ignored?: string;
  status: string;
  orderNsu: string;
  purchaseType?: string;
  emailMasked?: string | null;
  userId?: string | null;
  storeId?: string | null;
  subscriptionId?: string | null;
  orderId?: string | null;
  emailSent?: boolean;
  paymentRowId?: string | null;
}

export function maskEmail(email: string | null | undefined): string | null {
  const value = (email ?? '').trim();
  const at = value.indexOf('@');
  if (at <= 0 || at === value.length - 1) return null;
  const local = value.slice(0, at);
  const domain = value.slice(at + 1);
  const visible = local.slice(0, Math.min(2, local.length));
  return `${visible}***@${domain}`;
}

function errorMessage(error: unknown): string {
  if (error instanceof Error) return error.message;
  if (error && typeof error === 'object' && 'message' in error) {
    return String((error as { message?: unknown }).message ?? '');
  }
  return String(error);
}

async function loadPending(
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

async function loadPlan(
  service: SupabaseClient,
  pending: PendingSignupRow,
): Promise<{ id: string; slug: string; name: string; cycle_months: number } | null> {
  if (!pending.plan_id && !pending.plan_slug) return null;
  let query = service
    .from('plans')
    .select('id, slug, name, cycle_months');
  query = pending.plan_id
    ? query.eq('id', pending.plan_id)
    : query.eq('slug', String(pending.plan_slug ?? ''));
  const { data, error } = await query.maybeSingle();
  if (error) throw error;
  if (!data) return null;
  const row = data as Record<string, unknown>;
  return {
    id: String(row.id),
    slug: String(row.slug),
    name: String(row.name),
    cycle_months: Number(row.cycle_months ?? 1),
  };
}

async function findAuthUserByEmail(
  service: SupabaseClient,
  email: string,
): Promise<string | null> {
  for (let page = 1; page <= 10; page++) {
    const { data, error } = await service.auth.admin.listUsers({
      page,
      perPage: 200,
    });
    if (error) throw error;
    const users = data?.users ?? [];
    const match = users.find(
      (item) => (item.email ?? '').trim().toLowerCase() === email,
    );
    if (match?.id) return match.id;
    if (users.length < 200) break;
  }
  return null;
}

async function ensureSignupUser(
  service: SupabaseClient,
  pending: PendingSignupRow,
): Promise<string> {
  const email = pending.email.trim().toLowerCase();
  const { data: profile, error: profileError } = await service
    .from('profiles')
    .select('user_id')
    .ilike('email', email)
    .limit(1)
    .maybeSingle();
  if (profileError) throw profileError;
  if (profile?.user_id) return String(profile.user_id);

  const { data: created, error: createError } = await service.auth.admin
    .createUser({
      email,
      password: `Hx!${crypto.randomUUID()}aA1`,
      email_confirm: true,
      user_metadata: {
        name:
          pending.customer_name?.trim() ||
          pending.store_name?.trim() ||
          'Minha loja',
      },
    });
  if (!createError && created?.user?.id) return created.user.id;

  const fallbackId = await findAuthUserByEmail(service, email);
  if (fallbackId) return fallbackId;
  throw new Error(
    `Falha ao criar usuario: ${errorMessage(createError) || 'erro desconhecido'}`,
  );
}

async function nextPeriodEnd(
  service: SupabaseClient,
  storeId: string,
  cycleMonths: number,
): Promise<string> {
  const { data } = await service
    .from('subscriptions')
    .select('current_period_end')
    .eq('store_id', storeId)
    .in('status', ['active', 'trialing', 'past_due'])
    .order('current_period_end', { ascending: false })
    .limit(1)
    .maybeSingle();

  const now = new Date();
  const currentEnd = data?.current_period_end
    ? new Date(String(data.current_period_end))
    : null;
  const base =
    currentEnd && !Number.isNaN(currentEnd.getTime()) && currentEnd > now
      ? currentEnd
      : now;
  return addMonths(base, Math.max(Number(cycleMonths ?? 1), 1)).toISOString();
}

async function insertNotification(
  service: SupabaseClient,
  storeId: string | null | undefined,
  title: string,
  body: string,
  actionUrl: string,
): Promise<void> {
  if (!storeId) return;
  try {
    await service.from('notifications').insert({
      store_id: storeId,
      kind: 'SYSTEM',
      title,
      body,
      action_url: actionUrl,
    });
  } catch (error) {
    console.error('signup notification error', errorMessage(error));
  }
}

function paymentStatusRank(status: string): number {
  if (status === 'refunded' || status === 'charged_back') return 4;
  if (status === 'paid' || status === 'approved') return 3;
  if (status === 'canceled' || status === 'cancelled' || status === 'failed') {
    return 2;
  }
  return 1;
}

export async function completePendingSignup(
  service: SupabaseClient,
  input: CompleteOrderInput,
): Promise<CompleteOrderResult> {
  const pending = await loadPending(service, input.orderNsu);
  if (!pending) {
    return {
      ok: false,
      ignored: 'signup_not_found',
      status: 'unknown',
      orderNsu: input.orderNsu,
    };
  }
  if (String(pending.provider) !== input.provider) {
    return {
      ok: false,
      ignored: 'provider_mismatch',
      status: 'unknown',
      orderNsu: input.orderNsu,
      purchaseType: pending.purchase_type,
    };
  }

  const expectedAmount = Number(pending.amount_cents ?? 0);
  const receivedAmount = Number(input.amountCents ?? 0);
  if (
    input.paymentStatus === 'paid' &&
    (!Number.isFinite(receivedAmount) || receivedAmount < expectedAmount)
  ) {
    return {
      ok: false,
      ignored: 'amount_mismatch',
      status: 'failed',
      orderNsu: input.orderNsu,
      purchaseType: pending.purchase_type,
    };
  }

  const emailMasked = maskEmail(pending.email);
  const baseResult: CompleteOrderResult = {
    ok: true,
    status: pending.status,
    orderNsu: pending.order_nsu,
    purchaseType: pending.purchase_type,
    emailMasked,
    userId: pending.user_id,
    storeId: pending.store_id,
    subscriptionId: pending.subscription_id,
    orderId: pending.order_id,
  };

  if (input.paymentStatus === 'paid' && pending.status === 'completed') {
    return { ...baseResult, status: 'completed' };
  }
  if (pending.status === 'refunded' && input.paymentStatus === 'paid') {
    return { ...baseResult, status: 'refunded' };
  }

  const { data: existingPayment, error: existingError } = await service
    .from('payments')
    .select('id, status, paid_at, subscription_id')
    .eq('provider', input.provider)
    .eq('provider_order_id', input.providerPaymentId)
    .maybeSingle();
  if (existingError) throw existingError;

  const mappedPaymentStatus =
    input.paymentStatus === 'paid' ? 'paid' : input.paymentStatus;
  let storedPaymentStatus = mappedPaymentStatus;
  if (
    existingPayment &&
    paymentStatusRank(String(existingPayment.status ?? '')) >
      paymentStatusRank(mappedPaymentStatus)
  ) {
    storedPaymentStatus = String(existingPayment.status);
  }
  const paidAt =
    input.paymentStatus === 'paid'
      ? (existingPayment?.paid_at ??
        input.paidAt ??
        new Date().toISOString())
      : (existingPayment?.paid_at ?? null);

  const { data: paymentRow, error: paymentError } = await service
    .from('payments')
    .upsert(
      {
        store_id: pending.store_id ?? null,
        subscription_id:
          existingPayment?.subscription_id ?? pending.subscription_id ?? null,
        provider: input.provider,
        provider_order_id: input.providerPaymentId,
        status: storedPaymentStatus,
        amount_cents: receivedAmount,
        paid_at: paidAt,
        raw_payload: (input.rawPayload ?? {}) as JsonRecord,
        external_reference: input.orderNsu,
        preference_id: pending.provider_preference_id ?? null,
        payment_method: input.captureMethod ?? null,
        environment:
          pending.environment ?? input.environment ?? 'production',
        livemode: input.livemode ?? null,
        updated_at: new Date().toISOString(),
      },
      { onConflict: 'provider,provider_order_id' },
    )
    .select('id')
    .single();
  if (paymentError) throw paymentError;
  const paymentRowId = paymentRow?.id ? String(paymentRow.id) : null;

  if (input.paymentStatus !== 'paid') {
    if (input.paymentStatus === 'refunded') {
      await service
        .from('subscriptions')
        .update({
          status: 'canceled',
          canceled_at: new Date().toISOString(),
          updated_at: new Date().toISOString(),
        })
        .eq('provider', input.provider)
        .eq('provider_subscription_id', input.providerPaymentId)
        .in('status', ['active', 'trialing', 'past_due']);

      if (pending.purchase_type === 'course' && pending.course_id && pending.user_id) {
        await service
          .from('academy_enrollments')
          .update({ status: 'canceled' })
          .eq('user_id', pending.user_id)
          .eq('course_id', pending.course_id);
      }

      if (pending.purchase_type === 'suppliers' && pending.user_id) {
        await service
          .from('vip_supplier_purchases')
          .update({ status: 'refunded' })
          .eq('provider', input.provider)
          .eq('payment_id', input.providerPaymentId);
      }

      await service
        .from('pending_signups')
        .update({ status: 'refunded', last_error: null })
        .eq('id', pending.id);

      return {
        ...baseResult,
        status: 'refunded',
        paymentRowId,
      };
    }

    if (input.paymentStatus === 'pending') {
      return {
        ...baseResult,
        status: 'pending',
        paymentRowId,
      };
    }

    if (pending.status === 'pending') {
      await service
        .from('pending_signups')
        .update({ status: 'failed', last_error: 'payment_not_approved' })
        .eq('id', pending.id);
    }
    return {
      ...baseResult,
      status: input.paymentStatus,
      paymentRowId,
    };
  }

  const paidAtIso = pending.paid_at ?? input.paidAt ?? new Date().toISOString();

  const { error: markPaidError } = await service
    .from('pending_signups')
    .update({
      status: 'paid',
      provider_payment_id: input.providerPaymentId,
      invoice_slug: input.invoiceSlug ?? pending.invoice_slug,
      capture_method: input.captureMethod ?? pending.capture_method,
      paid_amount_cents: input.paidAmountCents ?? receivedAmount,
      paid_at: paidAtIso,
      environment: pending.environment ?? input.environment ?? 'production',
      last_error: null,
    })
    .eq('id', pending.id)
    .neq('status', 'completed');
  if (markPaidError) throw markPaidError;

  try {
    if (pending.purchase_type === 'course') {
      if (!pending.course_id || !pending.user_id) {
        throw new Error('Pedido de curso sem curso ou usuario.');
      }

      let orderId: string | null = null;
      const { data: existingOrder, error: existingOrderError } = await service
        .from('academy_orders')
        .select('id')
        .eq('provider', input.provider)
        .eq('provider_order_id', input.providerPaymentId)
        .maybeSingle();
      if (existingOrderError) throw existingOrderError;

      if (existingOrder?.id) {
        orderId = String(existingOrder.id);
      } else {
        const { data: createdOrder, error: orderError } = await service
          .from('academy_orders')
          .insert({
            user_id: pending.user_id,
            course_id: pending.course_id,
            amount_cents: expectedAmount,
            currency: 'BRL',
            status: 'paid',
            payment_mode:
              input.provider === 'infinitepay' ? 'infinitepay' : 'mercadopago',
            provider: input.provider,
            provider_order_id: input.providerPaymentId,
            checkout_payload: {
              order_nsu: pending.order_nsu,
              capture_method: input.captureMethod ?? null,
              environment: pending.environment ?? input.environment ?? null,
            },
            paid_at: paidAtIso,
          })
          .select('id')
          .single();
        if (orderError) throw orderError;
        orderId = String(createdOrder.id);
      }

      const { data: existingEnrollment, error: enrollmentLookupError } =
        await service
          .from('academy_enrollments')
          .select('id, status')
          .eq('user_id', pending.user_id)
          .eq('course_id', pending.course_id)
          .maybeSingle();
      if (enrollmentLookupError) throw enrollmentLookupError;

      if (!existingEnrollment) {
        const { error: enrollError } = await service
          .from('academy_enrollments')
          .insert({
            user_id: pending.user_id,
            course_id: pending.course_id,
            order_id: orderId,
            status: 'active',
            source: 'purchase',
          });
        if (enrollError) throw enrollError;
      } else if (
        !['active', 'completed'].includes(String(existingEnrollment.status))
      ) {
        const { error: reactivateError } = await service
          .from('academy_enrollments')
          .update({
            order_id: orderId,
            status: 'active',
            source: 'purchase',
            expires_at: null,
          })
          .eq('id', existingEnrollment.id);
        if (reactivateError) throw reactivateError;
      }

      const { error: completeError } = await service
        .from('pending_signups')
        .update({
          status: 'completed',
          completed_at: new Date().toISOString(),
          order_id: orderId,
          last_error: null,
        })
        .eq('id', pending.id);
      if (completeError) throw completeError;

      return {
        ...baseResult,
        status: 'completed',
        orderId,
        paymentRowId,
      };
    }

    if (pending.purchase_type === 'suppliers') {
      if (!pending.user_id) {
        throw new Error('Pedido de fornecedores sem usuario.');
      }

      const { error: purchaseError } = await service
        .from('vip_supplier_purchases')
        .upsert(
          {
            user_id: pending.user_id,
            store_id: pending.store_id ?? null,
            amount_cents: expectedAmount,
            currency: 'BRL',
            status: 'approved',
            provider: input.provider,
            external_reference: pending.order_nsu,
            payment_id: input.providerPaymentId,
            environment:
              pending.environment ?? input.environment ?? 'production',
            paid_at: paidAtIso,
            raw_payload: {
              order_nsu: pending.order_nsu,
              capture_method: input.captureMethod ?? null,
              environment:
                pending.environment ?? input.environment ?? null,
            },
          },
          { onConflict: 'external_reference' },
        );
      if (purchaseError) throw purchaseError;

      const { error: completeError } = await service
        .from('pending_signups')
        .update({
          status: 'completed',
          completed_at: new Date().toISOString(),
          last_error: null,
        })
        .eq('id', pending.id);
      if (completeError) throw completeError;

      await insertNotification(
        service,
        pending.store_id,
        'Lista de Fornecedores liberada',
        'Pagamento confirmado. O acesso aos fornecedores VIP ja esta disponivel.',
        '/fornecedores',
      );

      return {
        ...baseResult,
        status: 'completed',
        paymentRowId,
      };
    }

    const plan = await loadPlan(service, pending);
    if (!plan) throw new Error('Plano nao encontrado para o pagamento.');

    if (pending.purchase_type === 'renewal') {
      let storeId = pending.store_id;
      if (!storeId && pending.user_id) {
        const { data: member } = await service
          .from('store_members')
          .select('store_id')
          .eq('user_id', pending.user_id)
          .order('created_at', { ascending: true })
          .limit(1)
          .maybeSingle();
        storeId = member?.store_id ? String(member.store_id) : null;
      }

      if (!storeId) {
        if (!pending.user_id) {
          throw new Error('Usuario nao encontrado para a renovacao.');
        }
        const periodEnd = addMonths(
          new Date(),
          Math.max(Number(plan.cycle_months ?? 1), 1),
        ).toISOString();
        const { data: provisioned, error: provisionError } = await service.rpc(
          'provision_paid_signup',
          {
            p_user_id: pending.user_id,
            p_store_name: pending.store_name?.trim() || 'Minha loja',
            p_plan_slug: plan.slug,
            p_provider: input.provider,
            p_provider_subscription_id: input.providerPaymentId,
            p_period_end: periodEnd,
          },
        );
        if (provisionError) throw provisionError;
        const record =
          provisioned && typeof provisioned === 'object'
            ? (provisioned as Record<string, unknown>)
            : {};
        const newStoreId = String(record.store_id ?? '').trim() || null;
        const newSubscriptionId =
          String(record.subscription_id ?? '').trim() || null;
        if (!newStoreId) {
          throw new Error('Falha ao provisionar loja na renovacao.');
        }

        if (paymentRowId) {
          const { error: linkError } = await service
            .from('payments')
            .update({
              store_id: newStoreId,
              subscription_id: newSubscriptionId,
            })
            .eq('id', paymentRowId);
          if (linkError) throw linkError;
        }

        const { error: completeError } = await service
          .from('pending_signups')
          .update({
            status: 'completed',
            completed_at: new Date().toISOString(),
            user_id: pending.user_id,
            store_id: newStoreId,
            subscription_id: newSubscriptionId,
            last_error: null,
          })
          .eq('id', pending.id);
        if (completeError) throw completeError;

        await insertNotification(
          service,
          newStoreId,
          'Assinatura ativa',
          `Plano ${plan.name} liberado.`,
          '/assinatura',
        );

        return {
          ...baseResult,
          status: 'completed',
          storeId: newStoreId,
          subscriptionId: newSubscriptionId,
          paymentRowId,
        };
      }

      const { data: linkedSubscription } = await service
        .from('subscriptions')
        .select('id')
        .eq('provider', input.provider)
        .eq('provider_subscription_id', input.providerPaymentId)
        .maybeSingle();

      let subscriptionId = linkedSubscription?.id
        ? String(linkedSubscription.id)
        : null;

      if (!subscriptionId) {
        const periodEnd = await nextPeriodEnd(
          service,
          storeId,
          plan.cycle_months,
        );
        const { error: activationError } = await service.rpc(
          'activate_subscription',
          {
            p_store_id: storeId,
            p_plan_slug: plan.slug,
            p_provider: input.provider,
            p_provider_subscription_id: input.providerPaymentId,
            p_period_end: periodEnd,
            p_status: 'active',
          },
        );
        if (activationError) {
          const code = String(
            (activationError as { code?: string }).code ?? '',
          );
          if (code !== '23505') throw activationError;
        }

        const { data: subscription } = await service
          .from('subscriptions')
          .select('id')
          .eq('store_id', storeId)
          .eq('provider', input.provider)
          .eq('provider_subscription_id', input.providerPaymentId)
          .order('created_at', { ascending: false })
          .limit(1)
          .maybeSingle();
        subscriptionId = subscription?.id ? String(subscription.id) : null;
      }

      if (paymentRowId) {
        const { error: linkError } = await service
          .from('payments')
          .update({
            store_id: storeId,
            subscription_id: subscriptionId,
          })
          .eq('id', paymentRowId);
        if (linkError) throw linkError;
      }

      const { error: completeError } = await service
        .from('pending_signups')
        .update({
          status: 'completed',
          completed_at: new Date().toISOString(),
          user_id: pending.user_id,
          store_id: storeId,
          subscription_id: subscriptionId,
          last_error: null,
        })
        .eq('id', pending.id);
      if (completeError) throw completeError;

      await insertNotification(
        service,
        storeId,
        'Assinatura ativa',
        `Plano ${plan.name} liberado.`,
        '/assinatura',
      );

      return {
        ...baseResult,
        status: 'completed',
        storeId,
        subscriptionId,
        paymentRowId,
      };
    }

    const userId = pending.user_id ?? await ensureSignupUser(service, pending);
    const periodEnd = addMonths(
      new Date(),
      Math.max(Number(plan.cycle_months ?? 1), 1),
    ).toISOString();
    const { data: provisioned, error: provisionError } = await service.rpc(
      'provision_paid_signup',
      {
        p_user_id: userId,
        p_store_name: pending.store_name ?? 'Minha loja',
        p_plan_slug: plan.slug,
        p_provider: input.provider,
        p_provider_subscription_id: input.providerPaymentId,
        p_period_end: periodEnd,
      },
    );
    if (provisionError) throw provisionError;
    const provisionedRecord =
      provisioned && typeof provisioned === 'object'
        ? (provisioned as Record<string, unknown>)
        : {};
    const storeId = String(provisionedRecord.store_id ?? '') || null;
    const subscriptionId =
      String(provisionedRecord.subscription_id ?? '') || null;

    if (paymentRowId) {
      const { error: linkError } = await service
        .from('payments')
        .update({ store_id: storeId, subscription_id: subscriptionId })
        .eq('id', paymentRowId);
      if (linkError) throw linkError;
    }

    const { error: completeError } = await service
      .from('pending_signups')
      .update({
        status: 'completed',
        completed_at: new Date().toISOString(),
        user_id: userId,
        store_id: storeId,
        subscription_id: subscriptionId,
        last_error: null,
      })
      .eq('id', pending.id);
    if (completeError) throw completeError;

    await insertNotification(
      service,
      storeId,
      'Assinatura ativa',
      `Plano ${plan.name} liberado.`,
      '/assinatura',
    );

    return {
      ...baseResult,
      status: 'completed',
      userId,
      storeId,
      subscriptionId,
      paymentRowId,
    };
  } catch (error) {
    const message = errorMessage(error).slice(0, 500);
    try {
      await service
        .from('pending_signups')
        .update({
          provisioning_attempts: Number(pending.provisioning_attempts ?? 0) + 1,
          last_error: message,
        })
        .eq('id', pending.id);
    } catch (updateError) {
      console.error('signup provisioning error save failed', updateError);
    }
    throw error;
  }
}
