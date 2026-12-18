import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import {
  checkInfinitepayPayment,
  getInfinitepayWebhookToken,
  isInfinitepayPaymentConfirmed,
} from '../_shared/infinitepay.ts';
import { completePendingSignup } from '../_shared/signup_processor.ts';

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index++) {
    diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  }
  return diff === 0;
}

function errorMessage(error: unknown): string {
  if (error instanceof Error) return error.message;
  if (error && typeof error === 'object' && 'message' in error) {
    return String((error as { message?: unknown }).message ?? '');
  }
  return String(error);
}

async function saveEvent(
  service: SupabaseClient,
  eventId: string,
  payload: Record<string, unknown>,
): Promise<string | null> {
  const { data, error } = await service
    .from('webhook_events')
    .upsert(
      {
        provider: 'infinitepay',
        event_id: eventId,
        event_type: 'paid',
        payload,
      },
      { onConflict: 'provider,event_id' },
    )
    .select('id')
    .single();
  if (error) {
    console.error('infinitepay-webhook save event error', error.message);
    return null;
  }
  return data?.id ? String(data.id) : null;
}

async function finishEvent(
  service: SupabaseClient,
  eventId: string | null,
  error: string | null,
  processed: boolean,
): Promise<void> {
  if (!eventId) return;
  try {
    await service
      .from('webhook_events')
      .update({
        processed_at: processed ? new Date().toISOString() : null,
        error,
      })
      .eq('id', eventId);
  } catch (updateError) {
    console.error(
      'infinitepay-webhook finish event error',
      errorMessage(updateError),
    );
  }
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  const url = new URL(req.url);
  const expectedToken = getInfinitepayWebhookToken();
  if (expectedToken) {
    const provided = (url.searchParams.get('token') ?? '').trim();
    if (!timingSafeEqual(provided, expectedToken)) {
      return errorResponse('Token do webhook invalido.', 401);
    }
  }

  let body: Record<string, unknown> = {};
  try {
    const parsed = await req.json();
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      body = parsed as Record<string, unknown>;
    }
  } catch {
    return errorResponse('Corpo invalido.', 400);
  }

  const orderNsu = String(body.order_nsu ?? '').trim();
  const transactionNsu = String(body.transaction_nsu ?? '').trim();
  const slug = String(body.invoice_slug ?? body.slug ?? '').trim();
  if (!orderNsu || !transactionNsu || !slug) {
    return errorResponse('order_nsu, transaction_nsu e slug sao obrigatorios.', 400);
  }

  const service = getServiceClient();
  const eventId = `payment:${transactionNsu}:paid`;

  const { data: existing } = await service
    .from('webhook_events')
    .select('id, processed_at')
    .eq('provider', 'infinitepay')
    .eq('event_id', eventId)
    .maybeSingle();
  if (existing?.processed_at) {
    return jsonResponse({ ok: true, duplicate: true });
  }

  const { data: pending, error: pendingError } = await service
    .from('pending_signups')
    .select('id, order_nsu, amount_cents, status')
    .eq('order_nsu', orderNsu)
    .maybeSingle();
  if (pendingError) {
    console.error('infinitepay-webhook pending lookup error', pendingError.message);
    return errorResponse('Erro ao consultar o pedido.', 500);
  }

  const eventRowId = await saveEvent(service, eventId, body);

  if (!pending) {
    await finishEvent(service, eventRowId, 'signup_not_found', true);
    return jsonResponse({ ok: true, ignored: 'signup_not_found' });
  }

  let check;
  try {
    check = await checkInfinitepayPayment({
      orderNsu,
      transactionNsu,
      slug,
    });
  } catch (error) {
    console.error('infinitepay-webhook payment_check error', errorMessage(error));
    await finishEvent(service, eventRowId, errorMessage(error), false);
    return errorResponse('Falha ao confirmar o pagamento.', 502);
  }

  if (!check.success || !check.paid) {
    await finishEvent(service, eventRowId, 'payment_not_paid', false);
    return errorResponse('Pagamento ainda nao confirmado.', 400);
  }

  if (!isInfinitepayPaymentConfirmed(check, Number(pending.amount_cents ?? 0))) {
    console.error('infinitepay-webhook amount mismatch', {
      order_nsu: orderNsu,
      expected: pending.amount_cents,
      received: check.amountCents,
    });
    await finishEvent(service, eventRowId, 'amount_mismatch', true);
    return jsonResponse({ ok: true, ignored: 'amount_mismatch' });
  }

  try {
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
      rawPayload: { source: 'webhook', webhook: body, payment_check: check.raw },
      paidAt: new Date().toISOString(),
    });

    await finishEvent(
      service,
      eventRowId,
      result.ok ? null : (result.ignored ?? 'ignored'),
      true,
    );

    return jsonResponse({
      ok: result.ok,
      status: result.status,
      ignored: result.ignored ?? null,
    });
  } catch (error) {
    const message = errorMessage(error);
    console.error('infinitepay-webhook processing error', message);
    await finishEvent(service, eventRowId, message.slice(0, 500), false);
    return errorResponse('Erro ao liberar o acesso.', 500);
  }
});
