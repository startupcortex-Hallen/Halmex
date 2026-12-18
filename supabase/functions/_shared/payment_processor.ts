import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import {
  addMonths,
  getMercadoPagoEnvironment,
  isApproved,
  isRefunded,
  isRejected,
  mapSessionStatus,
  type MercadoPagoEnvironment,
  type MercadoPagoPayment,
  shouldKeepPreviousStatus,
  toCents,
  validatePaymentForSession,
} from './mercadopago.ts';
import { completePendingSignup } from './signup_processor.ts';

type JsonRecord = Record<string, unknown>;

export interface ProcessPaymentOptions {
  environment?: MercadoPagoEnvironment;
  allowedTestStoreId?: string | null;
}

export interface ProcessPaymentResult {
  ok: boolean;
  ignored?: string;
  status: string;
  effectiveStatus: string;
  target: 'subscription' | 'vip' | 'academy' | 'signup' | 'none';
  storeId: string | null;
  paymentRowId: string | null;
  sessionStatus?: string;
  orderStatus?: string;
  accessStatus?: string;
  signupStatus?: string;
  signupEmailMasked?: string | null;
  signupEmailSent?: boolean;
}

function normalizeEnvironment(value: unknown): MercadoPagoEnvironment | null {
  const text = typeof value === 'string' ? value.trim().toLowerCase() : '';
  if (text === 'production' || text === 'prod' || text === 'live') {
    return 'production';
  }
  if (text === 'test' || text === 'sandbox') return 'test';
  return null;
}

function emptyResult(
  ignored: string,
  status = 'unknown',
): ProcessPaymentResult {
  return {
    ok: false,
    ignored,
    status,
    effectiveStatus: status,
    target: 'none',
    storeId: null,
    paymentRowId: null,
  };
}

export async function processMercadoPagoPayment(
  service: SupabaseClient,
  payment: MercadoPagoPayment,
  options: ProcessPaymentOptions = {},
): Promise<ProcessPaymentResult> {
  const environment = options.environment ?? getMercadoPagoEnvironment();
  const allowedTestStoreId =
    options.allowedTestStoreId ??
    Deno.env.get('MERCADOPAGO_TEST_STORE_ID') ??
    null;
  const status = String(payment.status ?? 'unknown');
  const externalReference = String(payment.external_reference ?? '').trim();
  if (!externalReference) {
    return emptyResult('missing_external_reference', status);
  }

  const { data: session, error: sessionError } = await service
    .from('checkout_sessions')
    .select('*')
    .eq('id', externalReference)
    .eq('provider', 'mercadopago')
    .maybeSingle();
  if (sessionError) throw sessionError;

  const { data: vipPurchase, error: vipError } = session
    ? { data: null, error: null }
    : await service
        .from('vip_supplier_purchases')
        .select('*')
        .eq('id', externalReference)
        .eq('provider', 'mercadopago')
        .maybeSingle();
  if (vipError) throw vipError;

  const { data: academyOrder, error: academyError } =
    session || vipPurchase
      ? { data: null, error: null }
      : await service
          .from('academy_orders')
          .select('*')
          .eq('id', externalReference)
          .eq('provider', 'mercadopago')
          .maybeSingle();
  if (academyError) throw academyError;

  const { data: pendingSignupData, error: pendingSignupError } =
    session || vipPurchase || academyOrder
      ? { data: null, error: null }
      : await service
          .from('pending_signups')
          .select('*')
          .eq('order_nsu', externalReference)
          .eq('provider', 'mercadopago')
          .maybeSingle();
  if (pendingSignupError) throw pendingSignupError;
  const pendingSignup = pendingSignupData as Record<string, unknown> | null;

  if (!session && !vipPurchase && !academyOrder && !pendingSignup) {
    return emptyResult('checkout_not_found', status);
  }

  const checkoutPayload = (academyOrder?.checkout_payload ?? {}) as JsonRecord;
  const amountCents = toCents(payment.transaction_amount);
  const liveMode = payment.live_mode === true;
  const storeId = String(
    session?.store_id ??
      vipPurchase?.store_id ??
      checkoutPayload.store_id ??
      pendingSignup?.store_id ??
      '',
  ).trim();
  const expectedPreferenceId =
    session?.provider_preference_id ??
    vipPurchase?.preference_id ??
    checkoutPayload.preference_id ??
    pendingSignup?.provider_preference_id ??
    null;
  const storedEnvironment =
    normalizeEnvironment(session?.environment) ??
    normalizeEnvironment(vipPurchase?.environment) ??
    normalizeEnvironment(checkoutPayload.environment) ??
    normalizeEnvironment(pendingSignup?.environment);

  let validation: { ok: true } | { ok: false; reason: string };
  if (pendingSignup && !session && !vipPurchase && !academyOrder) {
    const pendingAmount = Number(pendingSignup.amount_cents ?? 0);
    const pendingCurrency = String(pendingSignup.currency ?? 'BRL')
      .trim()
      .toUpperCase();
    const paymentCurrency = String(payment.currency_id ?? '').trim().toUpperCase();
    const pendingEnvironment =
      normalizeEnvironment(pendingSignup.environment) ?? environment;
    const pendingPreference = String(
      pendingSignup.provider_preference_id ?? '',
    ).trim();
    const paymentPreference = String(payment.preference_id ?? '').trim();

    if (amountCents < pendingAmount) {
      validation = { ok: false, reason: 'amount_mismatch' };
    } else if (paymentCurrency !== pendingCurrency) {
      validation = { ok: false, reason: 'currency_mismatch' };
    } else if (pendingEnvironment !== environment) {
      validation = { ok: false, reason: 'environment_mismatch' };
    } else if (
      pendingPreference &&
      paymentPreference &&
      pendingPreference !== paymentPreference
    ) {
      validation = { ok: false, reason: 'preference_mismatch' };
    } else if (environment === 'production' && !liveMode) {
      validation = { ok: false, reason: 'sandbox_payment' };
    } else if (environment === 'test' && liveMode) {
      validation = { ok: false, reason: 'live_payment' };
    } else if (environment === 'test' && !(allowedTestStoreId ?? '').trim()) {
      validation = { ok: false, reason: 'test_store_not_configured' };
    } else {
      validation = { ok: true };
    }
  } else {
    validation = validatePaymentForSession({
      amountCents,
      currency: String(payment.currency_id ?? ''),
      environment,
      liveMode,
      sessionAmountCents: Number(
        session?.amount_cents ??
          vipPurchase?.amount_cents ??
          academyOrder?.amount_cents ??
          0,
      ),
      sessionCurrency: String(
        session?.currency ?? vipPurchase?.currency ?? academyOrder?.currency ?? 'BRL',
      ),
      sessionStoreId: storeId,
      allowedTestStoreId,
      storedEnvironment,
      expectedPreferenceId,
      paymentPreferenceId: payment.preference_id ?? null,
    });
  }
  if (!validation.ok) {
    return emptyResult(validation.reason, status);
  }

  if (pendingSignup && !session && !vipPurchase && !academyOrder) {
    const mappedPaymentStatus = isApproved(status)
      ? 'paid'
      : isRefunded(status)
        ? 'refunded'
        : isRejected(status)
          ? 'canceled'
          : 'pending';
    const result = await completePendingSignup(service, {
      orderNsu: externalReference,
      provider: 'mercadopago',
      providerPaymentId: String(payment.id),
      paymentStatus: mappedPaymentStatus,
      amountCents,
      captureMethod: payment.payment_method_id ?? null,
      environment,
      livemode: liveMode,
      rawPayload: payment,
      paidAt: payment.date_approved ?? new Date().toISOString(),
    });
    return {
      ok: result.ok,
      ignored: result.ignored,
      status,
      effectiveStatus: status,
      target: 'signup',
      storeId: result.storeId ?? (storeId || null),
      paymentRowId: result.paymentRowId ?? null,
      signupStatus: result.status,
      signupEmailMasked: result.emailMasked ?? null,
      signupEmailSent: result.emailSent ?? false,
    };
  }

  const target: ProcessPaymentResult['target'] = session
    ? 'subscription'
    : vipPurchase
      ? 'vip'
      : 'academy';

  const { data: existingPayment, error: existingError } = await service
    .from('payments')
    .select('id, status, paid_at, subscription_id')
    .eq('provider', 'mercadopago')
    .eq('provider_order_id', String(payment.id))
    .maybeSingle();
  if (existingError) throw existingError;

  const effectiveStatus =
    existingPayment && shouldKeepPreviousStatus(existingPayment.status, status)
      ? String(existingPayment.status)
      : status;
  const statusChanged =
    !existingPayment ||
    String(existingPayment.status ?? '') !== effectiveStatus;

  const paidAt = isApproved(effectiveStatus)
    ? (existingPayment?.paid_at ??
      payment.date_approved ??
      new Date().toISOString())
    : (existingPayment?.paid_at ?? null);

  const { data: paymentRow, error: paymentError } = await service
    .from('payments')
    .upsert(
      {
        store_id: storeId || null,
        subscription_id: existingPayment?.subscription_id ?? null,
        provider: 'mercadopago',
        provider_order_id: String(payment.id),
        status: effectiveStatus,
        amount_cents: amountCents,
        paid_at: paidAt,
        raw_payload: payment,
        external_reference: externalReference,
        preference_id: payment.preference_id ?? expectedPreferenceId,
        payment_method: payment.payment_method_id ?? null,
        environment: storedEnvironment ?? environment,
        livemode: liveMode,
        updated_at: new Date().toISOString(),
      },
      { onConflict: 'provider,provider_order_id' },
    )
    .select('id')
    .single();
  if (paymentError) throw paymentError;

  if (target === 'vip' && vipPurchase) {
    const { error: updateError } = await service
      .from('vip_supplier_purchases')
      .update({
        status: mapSessionStatus(effectiveStatus),
        payment_id: String(payment.id),
        preference_id: payment.preference_id ?? expectedPreferenceId,
        environment: storedEnvironment ?? environment,
        paid_at: isApproved(effectiveStatus)
          ? (payment.date_approved ?? new Date().toISOString())
          : (vipPurchase.paid_at ?? null),
        raw_payload: payment,
      })
      .eq('id', vipPurchase.id);
    if (updateError) throw updateError;

    if (storeId && statusChanged) {
      if (isApproved(effectiveStatus)) {
        await service.from('notifications').insert({
          store_id: storeId,
          kind: 'SYSTEM',
          title: 'Lista VIP liberada',
          body: 'Pagamento aprovado. A lista de fornecedores VIP esta liberada.',
          action_url: '/fornecedores',
        });
      }
      if (isRefunded(effectiveStatus)) {
        await service.from('notifications').insert({
          store_id: storeId,
          kind: 'SYSTEM',
          title: 'Acesso VIP encerrado',
          body: 'O pagamento foi reembolsado e o acesso a lista VIP foi encerrado.',
          action_url: '/fornecedores',
        });
      }
    }

    return {
      ok: true,
      status,
      effectiveStatus,
      target,
      storeId: storeId || null,
      paymentRowId: paymentRow?.id ?? null,
      accessStatus: mapSessionStatus(effectiveStatus),
    };
  }

  if (target === 'academy' && academyOrder) {
    const orderStatus = isApproved(effectiveStatus)
      ? 'paid'
      : isRefunded(effectiveStatus)
        ? 'refunded'
        : isRejected(effectiveStatus)
          ? 'failed'
          : 'pending';
    const courseTitle = String(checkoutPayload.course_title ?? 'Curso');

    const { error: orderError } = await service
      .from('academy_orders')
      .update({
        status: orderStatus,
        provider_order_id: String(payment.id),
        paid_at: isApproved(effectiveStatus)
          ? (payment.date_approved ?? new Date().toISOString())
          : (academyOrder.paid_at ?? null),
        checkout_payload: {
          ...checkoutPayload,
          payment: {
            id: String(payment.id),
            status: effectiveStatus,
            payment_method_id: payment.payment_method_id ?? null,
            live_mode: liveMode,
          },
        },
      })
      .eq('id', academyOrder.id);
    if (orderError) throw orderError;

    if (isApproved(effectiveStatus) && academyOrder.course_id) {
      const { data: existingEnrollment, error: enrollmentError } =
        await service
          .from('academy_enrollments')
          .select('id, status')
          .eq('user_id', academyOrder.user_id)
          .eq('course_id', academyOrder.course_id)
          .maybeSingle();
      if (enrollmentError) throw enrollmentError;

      if (!existingEnrollment) {
        const { error: insertError } = await service
          .from('academy_enrollments')
          .insert({
            user_id: academyOrder.user_id,
            course_id: academyOrder.course_id,
            order_id: academyOrder.id,
            status: 'active',
            source: 'purchase',
          });
        if (insertError) throw insertError;
      } else if (
        !['active', 'completed'].includes(String(existingEnrollment.status))
      ) {
        const { error: enrollError } = await service
          .from('academy_enrollments')
          .update({
            order_id: academyOrder.id,
            status: 'active',
            source: 'purchase',
            expires_at: null,
          })
          .eq('id', existingEnrollment.id);
        if (enrollError) throw enrollError;
      }
    }

    if (isRefunded(effectiveStatus) && academyOrder.course_id) {
      const { error: cancelError } = await service
        .from('academy_enrollments')
        .update({ status: 'canceled' })
        .eq('user_id', academyOrder.user_id)
        .eq('course_id', academyOrder.course_id);
      if (cancelError) throw cancelError;
    }

    if (storeId && statusChanged) {
      if (isApproved(effectiveStatus)) {
        await service.from('notifications').insert({
          store_id: storeId,
          kind: 'SYSTEM',
          title: 'Curso liberado',
          body: `O curso ${courseTitle} foi liberado.`,
          action_url: '/cursos/meus',
        });
      }
      if (isRefunded(effectiveStatus)) {
        await service.from('notifications').insert({
          store_id: storeId,
          kind: 'SYSTEM',
          title: 'Acesso ao curso encerrado',
          body: `O pagamento do curso ${courseTitle} foi reembolsado.`,
          action_url: '/cursos/meus',
        });
      }
    }

    return {
      ok: true,
      status,
      effectiveStatus,
      target,
      storeId: storeId || null,
      paymentRowId: paymentRow?.id ?? null,
      orderStatus,
    };
  }

  if (!session) {
    return emptyResult('checkout_not_found', status);
  }

  const sessionStatus = mapSessionStatus(effectiveStatus);
  const { error: sessionUpdateError } = await service
    .from('checkout_sessions')
    .update({
      status: sessionStatus,
      provider_payment_id: String(payment.id),
    })
    .eq('id', session.id);
  if (sessionUpdateError) throw sessionUpdateError;

  if (isApproved(effectiveStatus)) {
    const { data: plan, error: planError } = await service
      .from('plans')
      .select('id, slug, name, cycle_months')
      .eq('id', session.plan_id)
      .maybeSingle();
    if (planError) throw planError;
    if (!plan) {
      return {
        ok: false,
        ignored: 'plan_not_found',
        status,
        effectiveStatus,
        target,
        storeId: storeId || null,
        paymentRowId: paymentRow?.id ?? null,
        sessionStatus,
      };
    }

    const { data: linkedSubscription, error: linkedError } = await service
      .from('subscriptions')
      .select('id')
      .eq('provider', 'mercadopago')
      .eq('provider_subscription_id', String(payment.id))
      .maybeSingle();
    if (linkedError) throw linkedError;

    let subscriptionId = linkedSubscription?.id ?? null;

    if (!subscriptionId) {
      const { data: currentSubscription } = await service
        .from('subscriptions')
        .select('current_period_end')
        .eq('store_id', session.store_id)
        .in('status', ['active', 'trialing', 'past_due'])
        .order('current_period_end', { ascending: false })
        .limit(1)
        .maybeSingle();

      const now = new Date();
      const currentEnd = currentSubscription?.current_period_end
        ? new Date(String(currentSubscription.current_period_end))
        : null;
      const baseDate =
        currentEnd && !Number.isNaN(currentEnd.getTime()) && currentEnd > now
          ? currentEnd
          : now;
      const periodEnd = addMonths(
        baseDate,
        Math.max(Number(plan.cycle_months ?? 1), 1),
      ).toISOString();

      const { error: activationError } = await service.rpc(
        'activate_subscription',
        {
          p_store_id: session.store_id,
          p_plan_slug: plan.slug,
          p_provider: 'mercadopago',
          p_provider_subscription_id: String(payment.id),
          p_period_end: periodEnd,
          p_status: 'active',
        },
      );
      if (activationError) {
        const code = String((activationError as { code?: string }).code ?? '');
        if (code !== '23505') throw activationError;
      }

      const { data: subscription } = await service
        .from('subscriptions')
        .select('id')
        .eq('store_id', session.store_id)
        .eq('provider', 'mercadopago')
        .eq('provider_subscription_id', String(payment.id))
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();
      subscriptionId = subscription?.id ?? null;

      if (subscriptionId && statusChanged) {
        await service.from('notifications').insert({
          store_id: session.store_id,
          kind: 'SYSTEM',
          title: 'Assinatura ativa',
          body: `Plano ${plan.name} liberado via Mercado Pago.`,
          action_url: '/assinatura',
        });
      }
    }

    if (subscriptionId) {
      const { error: linkError } = await service
        .from('payments')
        .update({ subscription_id: subscriptionId })
        .eq('id', paymentRow.id);
      if (linkError) throw linkError;
    }

    return {
      ok: true,
      status,
      effectiveStatus,
      target,
      storeId: storeId || null,
      paymentRowId: paymentRow?.id ?? null,
      sessionStatus,
    };
  }

  if (isRefunded(effectiveStatus)) {
    const { data: subscription, error: subscriptionError } = await service
      .from('subscriptions')
      .select('id, status')
      .eq('store_id', session.store_id)
      .eq('provider', 'mercadopago')
      .eq('provider_subscription_id', String(payment.id))
      .in('status', ['active', 'trialing', 'past_due'])
      .maybeSingle();
    if (subscriptionError) throw subscriptionError;

    if (subscription?.id) {
      const { error: cancelError } = await service
        .from('subscriptions')
        .update({ status: 'canceled', canceled_at: new Date().toISOString() })
        .eq('id', subscription.id);
      if (cancelError) throw cancelError;

      if (statusChanged) {
        await service.from('notifications').insert({
          store_id: session.store_id,
          kind: 'SYSTEM',
          title: 'Assinatura cancelada',
          body: 'O pagamento foi reembolsado e o acesso sera encerrado.',
          action_url: '/assinatura',
        });
      }
    }
  }

  return {
    ok: true,
    status,
    effectiveStatus,
    target,
    storeId: storeId || null,
    paymentRowId: paymentRow?.id ?? null,
    sessionStatus,
  };
}
