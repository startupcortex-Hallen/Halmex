import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

const encoder = new TextEncoder();

function hex(buffer: ArrayBuffer): string {
  return Array.from(new Uint8Array(buffer))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

async function hmacSha1(secret: string, body: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-1' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', key, encoder.encode(body));
  return hex(signature);
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index++) {
    diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  }
  return diff === 0;
}

function serviceClient() {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) throw new Error('Supabase service credentials are not configured');
  return createClient(url, key, { auth: { persistSession: false } });
}

serve(async (req) => {
  if (req.method !== 'POST') return new Response('Method not allowed', { status: 405 });

  const rawBody = await req.text();
  const signature = new URL(req.url).searchParams.get('signature') ?? '';
  const token = Deno.env.get('KIWIFY_WEBHOOK_TOKEN') ?? '';

  if (!token) {
    console.error('KIWIFY_WEBHOOK_TOKEN is not configured');
    return new Response('Webhook token not configured', { status: 500 });
  }

  const expected = await hmacSha1(token, rawBody);
  if (!safeEqual(signature.toLowerCase(), expected)) {
    return new Response('Invalid signature', { status: 401 });
  }

  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(rawBody);
  } catch {
    return new Response('Invalid JSON', { status: 400 });
  }

  const orderId = String(payload.order_id ?? '');
  const eventType = String(payload.webhook_event_type ?? '');
  const orderStatus = String(payload.order_status ?? '');
  const eventId = `${orderId}:${eventType}`;
  if (!orderId || !eventType) return new Response('Missing event identifiers', { status: 400 });

  const service = serviceClient();

  const { data: existing } = await service
    .from('webhook_events')
    .select('id, processed_at')
    .eq('provider', 'kiwify')
    .eq('event_id', eventId)
    .maybeSingle();

  if (existing?.processed_at) {
    return new Response(JSON.stringify({ ok: true, duplicate: true }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const { data: eventRow } = await service
    .from('webhook_events')
    .upsert(
      {
        provider: 'kiwify',
        event_id: eventId,
        event_type: eventType,
        payload,
      },
      { onConflict: 'provider,event_id' },
    )
    .select()
    .single();

  try {
    const isTest = payload.test === true || orderId.startsWith('test_');
    const metadata = (payload.metadata ?? {}) as Record<string, unknown>;
    const customer = (payload.customer ?? {}) as Record<string, unknown>;
    const product = (payload.product ?? {}) as Record<string, unknown>;
    const subscription = (payload.subscription ?? {}) as Record<string, unknown>;

    let storeId = String(metadata.store_id ?? '');
    if (!storeId && customer.email) {
      const { data: profile } = await service
        .from('profiles')
        .select('user_id')
        .eq('email', String(customer.email))
        .maybeSingle();
      if (profile?.user_id) {
        const { data: store } = await service
          .from('stores')
          .select('id')
          .eq('owner_id', profile.user_id)
          .is('deleted_at', null)
          .limit(1)
          .maybeSingle();
        storeId = store?.id ?? '';
      }
    }

    if (!storeId) {
      await service
        .from('webhook_events')
        .update({ processed_at: new Date().toISOString(), error: 'store not found' })
        .eq('id', eventRow?.id);
      return new Response(JSON.stringify({ ok: true, ignored: 'store_not_found' }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      });
    }

    const offerId = String(product.offer_id ?? payload.offer_id ?? '');
    let planSlug = String(metadata.plan_slug ?? 'mensal');
    if (offerId) {
      const { data: plan } = await service
        .from('plans')
        .select('slug')
        .eq('kiwify_offer_id', offerId)
        .maybeSingle();
      if (plan?.slug) planSlug = plan.slug;
    }

    const amountCents = Math.round(Number(payload.order_total ?? payload.amount ?? 0) * 100);
    const paymentStatus = orderStatus || eventType;

    await service.from('payments').upsert(
      {
        store_id: storeId,
        provider: 'kiwify',
        provider_order_id: orderId,
        status: paymentStatus,
        amount_cents: amountCents,
        paid_at: eventType === 'order_approved' ? new Date().toISOString() : null,
        raw_payload: payload,
      },
      { onConflict: 'provider_order_id' },
    );

    if (!isTest) {
      if (eventType === 'order_approved' || eventType === 'subscription_renewed') {
        const nextPayment = subscription.next_payment
          ? new Date(String(subscription.next_payment))
          : new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
        await service.rpc('activate_subscription', {
          p_store_id: storeId,
          p_plan_slug: planSlug,
          p_provider: 'kiwify',
          p_provider_subscription_id: String(
            subscription.id ?? payload.subscription_id ?? orderId,
          ),
          p_period_end: nextPayment.toISOString(),
          p_status: 'active',
        });
        await service.from('notifications').insert({
          store_id: storeId,
          kind: 'SYSTEM',
          title: 'Assinatura ativa',
          body: `Plano ${planSlug} liberado com sucesso.`,
          action_url: '/assinatura',
        });
      } else if (
        eventType === 'order_refunded' ||
        eventType === 'chargeback' ||
        eventType === 'subscription_canceled'
      ) {
        await service
          .from('subscriptions')
          .update({ status: 'canceled', canceled_at: new Date().toISOString() })
          .eq('store_id', storeId)
          .in('status', ['active', 'trialing', 'past_due']);
      }
    }

    await service
      .from('webhook_events')
      .update({ processed_at: new Date().toISOString(), error: null })
      .eq('id', eventRow?.id);

    return new Response(JSON.stringify({ ok: true }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  } catch (error) {
    console.error(error);
    await service
      .from('webhook_events')
      .update({ error: String(error) })
      .eq('id', eventRow?.id);
    return new Response('Processing error', { status: 500 });
  }
});
