import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import {
  allowsUnsignedWebhook,
  assertMercadoPagoEnvironment,
  extractUrlToken,
  getMercadoPagoEnvironment,
  getPayment,
  getWebhookUrlToken,
  timingSafeEqual,
  verifyWebhookSignature,
} from '../_shared/mercadopago.ts';
import { processMercadoPagoPayment } from '../_shared/payment_processor.ts';

interface WebhookEventRow {
  id: string;
}

interface ExistingEventRow {
  id: string;
  processed_at: string | null;
}

async function saveEvent(
  service: SupabaseClient,
  eventId: string,
  eventType: string,
  payload: Record<string, unknown>,
): Promise<WebhookEventRow | null> {
  const { data } = await service
    .from('webhook_events')
    .upsert(
      {
        provider: 'mercadopago',
        event_id: eventId,
        event_type: eventType,
        payload,
      },
      { onConflict: 'provider,event_id' },
    )
    .select('id')
    .single();
  return data as WebhookEventRow | null;
}

async function finishEvent(
  service: SupabaseClient,
  eventId: string | null,
  error: string | null,
  processed: boolean,
): Promise<void> {
  if (!eventId) return;
  await service
    .from('webhook_events')
    .update({
      processed_at: processed ? new Date().toISOString() : null,
      error,
    })
    .eq('id', eventId);
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  const url = new URL(req.url);
  let body: Record<string, unknown> = {};
  try {
    body = (await req.json()) as Record<string, unknown>;
  } catch {
    body = {};
  }

  const type = String(
    url.searchParams.get('type') ?? url.searchParams.get('topic') ?? body.type ?? '',
  ).trim();
  const dataId = String(
    url.searchParams.get('data.id') ??
      url.searchParams.get('id') ??
      (body.data as Record<string, unknown> | undefined)?.id ??
      body.id ??
      '',
  ).trim();

  if (!dataId) return errorResponse('data.id ausente', 400);

  const environment = getMercadoPagoEnvironment();
  try {
    assertMercadoPagoEnvironment(environment);
  } catch (error) {
    console.error('mercadopago-webhook environment mismatch', error);
    return errorResponse('Configuracao do Mercado Pago invalida', 500);
  }
  const webhookSecret = (Deno.env.get('MERCADOPAGO_WEBHOOK_SECRET') ?? '').trim();
  const webhookUrlToken = getWebhookUrlToken();
  const providedUrlToken =
    extractUrlToken(req.url) || (url.searchParams.get('token') ?? '').trim();

  if (webhookSecret) {
    const valid = await verifyWebhookSignature({
      signature: req.headers.get('x-signature'),
      requestId: req.headers.get('x-request-id'),
      dataId,
      secret: webhookSecret,
      maxAgeSeconds: 300,
    });
    if (!valid) return errorResponse('Assinatura invalida', 401);
  } else if (webhookUrlToken) {
    if (!timingSafeEqual(providedUrlToken, webhookUrlToken)) {
      return errorResponse('Token do webhook invalido', 401);
    }
  } else if (!allowsUnsignedWebhook(environment)) {
    console.error(
      'MERCADOPAGO_WEBHOOK_SECRET e MERCADOPAGO_WEBHOOK_URL_TOKEN ausentes em producao',
    );
    return errorResponse('Webhook secret nao configurado', 500);
  } else {
    console.warn(
      'Webhook sem assinatura nem token de URL: evento sera validado apenas consultando a API do Mercado Pago',
    );
  }

  const service = getServiceClient();

  if (type !== 'payment') {
    const unsupportedId = `${type || 'unknown'}:${dataId}`;
    const event = await saveEvent(service, unsupportedId, type || 'unknown', {
      type,
      data_id: dataId,
      body,
    });
    await finishEvent(service, event?.id ?? null, 'topic nao suportado', true);
    return jsonResponse({ ok: true, ignored: type || 'unknown' });
  }

  let payment;
  try {
    payment = await getPayment(dataId);
  } catch (error) {
    const message = String(error);
    if (message.includes('(404)')) {
      return jsonResponse({ ok: true, ignored: 'payment_not_found' });
    }
    console.error('mercadopago-webhook fetch error', error);
    return errorResponse('Falha ao consultar o pagamento', 502);
  }

  const status = String(payment.status ?? 'unknown');
  const eventId = `payment:${payment.id}:${status}`;

  const { data: existing } = await service
    .from('webhook_events')
    .select('id, processed_at')
    .eq('provider', 'mercadopago')
    .eq('event_id', eventId)
    .maybeSingle<ExistingEventRow>();

  if (existing?.processed_at) {
    return jsonResponse({ ok: true, duplicate: true });
  }

  const event = await saveEvent(service, eventId, 'payment', {
    type,
    data_id: dataId,
    payment,
  });

  try {
    const result = await processMercadoPagoPayment(service, payment, {
      environment,
    });

    if (!result.ok) {
      const retryable = result.ignored === 'plan_not_found';
      await finishEvent(
        service,
        event?.id ?? null,
        result.ignored ?? 'ignored',
        !retryable,
      );
      if (retryable) {
        console.error('mercadopago-webhook: plano nao encontrado', {
          payment_id: payment.id,
          external_reference: payment.external_reference,
        });
        return errorResponse('Plano nao encontrado para ativar a assinatura', 500);
      }
      return jsonResponse({
        ok: true,
        ignored: result.ignored,
        status,
        environment,
      });
    }

    await finishEvent(service, event?.id ?? null, null, true);

    return jsonResponse({
      ok: true,
      status,
      effective_status: result.effectiveStatus,
      target: result.target,
      session_status: result.sessionStatus,
      order_status: result.orderStatus,
      access_status: result.accessStatus,
      signup_status: result.signupStatus,
      environment,
    });
  } catch (error) {
    console.error('mercadopago-webhook error', error);
    await finishEvent(service, event?.id ?? null, String(error), false);
    return errorResponse('Erro ao processar pagamento', 500);
  }
});
