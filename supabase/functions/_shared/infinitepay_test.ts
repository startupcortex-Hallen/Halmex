import assert from 'node:assert/strict';
import test from 'node:test';

import {
  checkInfinitepayPayment,
  createInfinitepayLink,
  isInfinitepayPaymentConfirmed,
} from './infinitepay.ts';

const originalFetch = globalThis.fetch;

function mockFetchJson(status: number, body: unknown) {
  globalThis.fetch = (async () =>
    new Response(JSON.stringify(body), {
      status,
      headers: { 'Content-Type': 'application/json' },
    })) as typeof fetch;
}

test.beforeEach(() => {
  process.env.HALMEX_INFINITEPAY_API_KEY = 'inchk_test_key_for_unit_tests';
  process.env.HALMEX_INFINITEPAY_HANDLE = 'loja-teste';
});

test.after(() => {
  globalThis.fetch = originalFetch;
});

test('confirma apenas pagamento pago com valor exato do pedido', () => {
  const base = { success: true, paid: true, amountCents: 2999 };
  assert.equal(isInfinitepayPaymentConfirmed(base, 2999), true);
  assert.equal(isInfinitepayPaymentConfirmed({ ...base, paid: false }, 2999), false);
  assert.equal(isInfinitepayPaymentConfirmed({ ...base, success: false }, 2999), false);
  assert.equal(isInfinitepayPaymentConfirmed({ ...base, amountCents: 100 }, 2999), false);
  assert.equal(isInfinitepayPaymentConfirmed({ ...base, amountCents: 5998 }, 2999), false);
  assert.equal(isInfinitepayPaymentConfirmed({ ...base, amountCents: 0 }, 0), false);
});

test('payment_check exige paid true e devolve valores em centavos', async () => {
  mockFetchJson(200, {
    success: true,
    paid: true,
    amount: 100,
    paid_amount: 105,
    installments: 1,
    capture_method: 'pix',
  });
  const result = await checkInfinitepayPayment({
    orderNsu: 'halmex-pedido-1',
    transactionNsu: 'tx-1',
    slug: 'slug-1',
  });
  assert.equal(result.success, true);
  assert.equal(result.paid, true);
  assert.equal(result.amountCents, 100);
  assert.equal(result.paidAmountCents, 105);
  assert.equal(result.captureMethod, 'pix');
  assert.equal(isInfinitepayPaymentConfirmed(result, 100), true);
});

test('payment_check com success false nunca confirma pagamento', async () => {
  mockFetchJson(200, { success: false });
  const result = await checkInfinitepayPayment({
    orderNsu: 'halmex-pedido-2',
    transactionNsu: 'tx-2',
    slug: 'slug-2',
  });
  assert.equal(result.success, false);
  assert.equal(result.paid, false);
  assert.equal(isInfinitepayPaymentConfirmed(result, 100), false);
});

test('criação de link rejeita valor abaixo de R$ 1,00 antes da API', async () => {
  let called = false;
  globalThis.fetch = (async () => {
    called = true;
    return new Response('{}', { status: 200 });
  }) as typeof fetch;
  await assert.rejects(
    () =>
      createInfinitepayLink({
        orderNsu: 'halmex-pedido-3',
        amountCents: 10,
        description: 'Teste',
      }),
    /Valor minimo/,
  );
  assert.equal(called, false);
});

test('criação de link aceita checkout HTTPS e ignora cliente inválido', async () => {
  let sentBody: Record<string, unknown> | null = null;
  globalThis.fetch = (async (_url: unknown, init?: RequestInit) => {
    sentBody = JSON.parse(String(init?.body ?? '{}'));
    return new Response(
      JSON.stringify({ checkout_url: 'https://checkout.infinitepay.io/loja/abc' }),
      { status: 200 },
    );
  }) as typeof fetch;
  const result = await createInfinitepayLink({
    orderNsu: 'halmex-pedido-4',
    amountCents: 2999,
    description: 'Plano Mensal',
    customer: { name: 'ut', email: 'teste@example.com' },
  });
  assert.equal(result.checkoutUrl, 'https://checkout.infinitepay.io/loja/abc');
  const customer = sentBody?.customer as Record<string, unknown> | undefined;
  assert.equal(customer?.name, undefined);
  assert.equal(customer?.email, 'teste@example.com');
});
