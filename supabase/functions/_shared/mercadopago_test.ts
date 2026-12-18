import assert from 'node:assert/strict';
import test from 'node:test';

import {
  addMonths,
  assertMercadoPagoEnvironment,
  buildPreferenceBody,
  buildReturnUrl,
  buildSignatureManifest,
  detectTokenEnvironment,
  extractUrlToken,
  getMercadoPagoEnvironment,
  hmacSha256Hex,
  isApproved,
  isPending,
  isRefunded,
  isRejected,
  mapSessionStatus,
  parseSignatureHeader,
  resolveCheckoutUrl,
  shouldKeepPreviousStatus,
  statusRank,
  toAmount,
  toCents,
  validatePaymentForSession,
  verifyWebhookSignature,
} from './mercadopago.ts';

test('hmacSha256Hex matches the RFC test vector', async () => {
  const digest = await hmacSha256Hex('key', 'The quick brown fox jumps over the lazy dog');
  assert.equal(
    digest,
    'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
  );
});

test('parseSignatureHeader reads ts and v1 values', () => {
  const parsed = parseSignatureHeader('ts=1700000000,v1=abc,v1=def');
  assert.equal(parsed.ts, '1700000000');
  assert.deepEqual(parsed.v1, ['abc', 'def']);
});

test('buildSignatureManifest follows Mercado Pago format', () => {
  assert.equal(
    buildSignatureManifest('123', 'req-1', '1700000000'),
    'id:123;request-id:req-1;ts:1700000000;',
  );
  assert.equal(
    buildSignatureManifest('123', null, '1700000000'),
    'id:123;request-id:;ts:1700000000;',
  );
});

test('verifyWebhookSignature accepts a valid signature and rejects tampering', async () => {
  const secret = 'super-secret';
  const dataId = '999';
  const requestId = 'request-abc';
  const ts = String(Math.floor(Date.now() / 1000));
  const expected = await hmacSha256Hex(
    secret,
    buildSignatureManifest(dataId, requestId, ts),
  );

  assert.equal(
    await verifyWebhookSignature({
      signature: `ts=${ts},v1=${expected}`,
      requestId,
      dataId,
      secret,
    }),
    true,
  );

  assert.equal(
    await verifyWebhookSignature({
      signature: `ts=${ts},v1=${expected}`,
      requestId,
      dataId: '1000',
      secret,
    }),
    false,
  );

  assert.equal(
    await verifyWebhookSignature({
      signature: '',
      requestId,
      dataId,
      secret,
    }),
    false,
  );

  assert.equal(
    await verifyWebhookSignature({
      signature: `ts=${ts},v1=${expected}`,
      requestId,
      dataId,
      secret: '',
    }),
    false,
  );
});

test('verifyWebhookSignature rejects stale timestamps', async () => {
  const secret = 'super-secret';
  const dataId = '999';
  const requestId = 'request-abc';
  const ts = '1700000000';
  const expected = await hmacSha256Hex(
    secret,
    buildSignatureManifest(dataId, requestId, ts),
  );

  assert.equal(
    await verifyWebhookSignature({
      signature: `ts=${ts},v1=${expected}`,
      requestId,
      dataId,
      secret,
    }),
    false,
  );
  assert.equal(
    await verifyWebhookSignature({
      signature: `ts=${ts},v1=${expected}`,
      requestId,
      dataId,
      secret,
      maxAgeSeconds: 0,
    }),
    true,
  );
});

test('detectTokenEnvironment reads the Mercado Pago credential type', () => {
  assert.equal(detectTokenEnvironment('TEST-123'), 'test');
  assert.equal(detectTokenEnvironment('APP_USR-123'), 'production');
  assert.equal(detectTokenEnvironment(' app_usr-live '), 'production');
  assert.equal(detectTokenEnvironment(''), null);
  assert.equal(detectTokenEnvironment(undefined), null);
});

test('extractUrlToken tolerates Mercado Pago query appending', () => {
  assert.equal(
    extractUrlToken('https://x.supabase.co/webhook?token=abc123&type=payment'),
    'abc123',
  );
  assert.equal(
    extractUrlToken('https://x.supabase.co/webhook?token=abc123?data.id=1&type=payment'),
    'abc123',
  );
  assert.equal(
    extractUrlToken('https://x.supabase.co/webhook?type=payment&token=abc%2F123'),
    'abc/123',
  );
  assert.equal(extractUrlToken('https://x.supabase.co/webhook'), '');
  assert.equal(extractUrlToken('https://x.supabase.co/webhook?type=payment'), '');
});

test('getMercadoPagoEnvironment never disagrees with the access token', () => {
  const originalToken = process.env.MERCADOPAGO_ACCESS_TOKEN;
  const originalEnvironment = process.env.MERCADOPAGO_ENV;
  try {
    process.env.MERCADOPAGO_ACCESS_TOKEN = 'APP_USR-live-token';
    process.env.MERCADOPAGO_ENV = 'test';
    assert.equal(getMercadoPagoEnvironment(), 'production');

    process.env.MERCADOPAGO_ACCESS_TOKEN = 'TEST-sandbox-token';
    process.env.MERCADOPAGO_ENV = 'production';
    assert.equal(getMercadoPagoEnvironment(), 'test');

    delete process.env.MERCADOPAGO_ACCESS_TOKEN;
    process.env.MERCADOPAGO_ENV = 'production';
    assert.equal(getMercadoPagoEnvironment(), 'production');

    process.env.MERCADOPAGO_ENV = 'test';
    assert.equal(getMercadoPagoEnvironment(), 'test');
  } finally {
    if (originalToken === undefined) {
      delete process.env.MERCADOPAGO_ACCESS_TOKEN;
    } else {
      process.env.MERCADOPAGO_ACCESS_TOKEN = originalToken;
    }
    if (originalEnvironment === undefined) {
      delete process.env.MERCADOPAGO_ENV;
    } else {
      process.env.MERCADOPAGO_ENV = originalEnvironment;
    }
  }
});

test('assertMercadoPagoEnvironment rejects mismatched credentials', () => {
  assert.throws(
    () => assertMercadoPagoEnvironment('test', 'APP_USR-live-token'),
    /environment mismatch/i,
  );
  assert.throws(
    () => assertMercadoPagoEnvironment('production', 'TEST-sandbox-token'),
    /environment mismatch/i,
  );
  assert.doesNotThrow(() =>
    assertMercadoPagoEnvironment('production', 'APP_USR-live-token')
  );
  assert.doesNotThrow(() =>
    assertMercadoPagoEnvironment('production', 'custom-token')
  );
});

test('resolveCheckoutUrl prefers sandbox in test environment', () => {
  assert.equal(
    resolveCheckoutUrl('test', 'https://prod', 'https://sandbox'),
    'https://sandbox',
  );
  assert.equal(
    resolveCheckoutUrl('production', 'https://prod', 'https://sandbox'),
    'https://prod',
  );
  assert.equal(resolveCheckoutUrl('test', 'https://prod'), 'https://prod');
  assert.equal(resolveCheckoutUrl('production'), null);
});

test('amount helpers keep cents stable', () => {
  assert.equal(toCents('29.99'), 2999);
  assert.equal(toCents(79.9), 7990);
  assert.equal(toCents(null), 0);
  assert.equal(toAmount(2999), 29.99);
  assert.equal(toAmount(0), 0);
});

test('addMonths clips the day to the last day of the month', () => {
  const jan31 = new Date('2026-01-31T12:00:00.000Z');
  assert.equal(addMonths(jan31, 1).toISOString(), '2026-02-28T12:00:00.000Z');
  assert.equal(addMonths(jan31, 12).toISOString(), '2027-01-31T12:00:00.000Z');
  assert.equal(addMonths(new Date('2026-03-15T00:00:00.000Z'), 3).toISOString(), '2026-06-15T00:00:00.000Z');
});

test('buildReturnUrl only generates https URLs', () => {
  assert.equal(
    buildReturnUrl('https://app.example.com/Brique-web/', 'success'),
    'https://app.example.com/Brique-web/checkout-return.html?status=success',
  );
  assert.equal(buildReturnUrl('http://localhost:8080', 'success'), null);
  assert.equal(buildReturnUrl('', 'success'), null);
  assert.equal(buildReturnUrl(null, 'success'), null);
});

test('payment status helpers cover the expected states', () => {
  assert.equal(isApproved('approved'), true);
  assert.equal(isApproved('pending'), false);
  assert.equal(isPending('in_process'), true);
  assert.equal(isPending('authorized'), true);
  assert.equal(isRefunded('refunded'), true);
  assert.equal(isRefunded('charged_back'), true);
  assert.equal(isRejected('rejected'), true);
  assert.equal(isRejected('cancelled'), true);
});

test('mapSessionStatus normalizes Mercado Pago statuses', () => {
  assert.equal(mapSessionStatus('approved'), 'approved');
  assert.equal(mapSessionStatus('pending'), 'pending');
  assert.equal(mapSessionStatus('in_process'), 'pending');
  assert.equal(mapSessionStatus('authorized'), 'pending');
  assert.equal(mapSessionStatus('rejected'), 'rejected');
  assert.equal(mapSessionStatus('cancelled'), 'canceled');
  assert.equal(mapSessionStatus('refunded'), 'refunded');
  assert.equal(mapSessionStatus('charged_back'), 'charged_back');
  assert.equal(mapSessionStatus(null), 'unknown');
});

test('validatePaymentForSession blocks tampering and wrong environments', () => {
  const base = {
    amountCents: 2999,
    currency: 'BRL',
    environment: 'test' as const,
    liveMode: false,
    sessionAmountCents: 2999,
    sessionCurrency: 'BRL',
    sessionStoreId: 'store-1',
    allowedTestStoreId: 'store-1',
  };

  assert.deepEqual(validatePaymentForSession(base), { ok: true });
  assert.deepEqual(
    validatePaymentForSession({ ...base, amountCents: 3000 }),
    { ok: true },
  );
  assert.deepEqual(
    validatePaymentForSession({ ...base, amountCents: 1999 }),
    { ok: false, reason: 'amount_mismatch' },
  );
  assert.deepEqual(
    validatePaymentForSession({ ...base, currency: 'USD' }),
    { ok: false, reason: 'currency_mismatch' },
  );
  assert.deepEqual(
    validatePaymentForSession({ ...base, liveMode: true }),
    { ok: false, reason: 'live_payment' },
  );
  assert.deepEqual(
    validatePaymentForSession({
      ...base,
      environment: 'production',
      liveMode: false,
      allowedTestStoreId: null,
    }),
    { ok: false, reason: 'sandbox_payment' },
  );
  assert.deepEqual(
    validatePaymentForSession({ ...base, allowedTestStoreId: null }),
    { ok: false, reason: 'test_store_not_configured' },
  );
  assert.deepEqual(
    validatePaymentForSession({ ...base, allowedTestStoreId: 'store-2' }),
    { ok: false, reason: 'test_store_not_allowed' },
  );
  assert.deepEqual(
    validatePaymentForSession({
      ...base,
      sessionStoreId: 'store-2',
      allowedTestStoreId: 'store-1, store-2',
    }),
    { ok: true },
  );
  assert.deepEqual(
    validatePaymentForSession({
      ...base,
      environment: 'production',
      liveMode: true,
      allowedTestStoreId: null,
    }),
    { ok: true },
  );
  assert.deepEqual(
    validatePaymentForSession({
      ...base,
      environment: 'production',
      liveMode: true,
      allowedTestStoreId: null,
      storedEnvironment: 'test',
    }),
    { ok: false, reason: 'environment_mismatch' },
  );
  assert.deepEqual(
    validatePaymentForSession({
      ...base,
      expectedPreferenceId: 'pref-a',
      paymentPreferenceId: 'pref-b',
    }),
    { ok: false, reason: 'preference_mismatch' },
  );
});

test('stale statuses never downgrade a payment', () => {
  assert.ok(statusRank('refunded') > statusRank('approved'));
  assert.ok(statusRank('approved') > statusRank('pending'));
  assert.equal(shouldKeepPreviousStatus('approved', 'pending'), true);
  assert.equal(shouldKeepPreviousStatus('refunded', 'approved'), true);
  assert.equal(shouldKeepPreviousStatus('pending', 'approved'), false);
  assert.equal(shouldKeepPreviousStatus('approved', 'refunded'), false);
});

test('buildPreferenceBody builds a BRL item and safe return URLs', () => {
  const body = buildPreferenceBody({
    plan: {
      id: 'plan-1',
      name: 'Mensal',
      description: 'Plano mensal',
      price_cents: 2999,
    },
    storeId: 'store-1',
    sessionId: 'session-1',
    payerEmail: 'buyer@example.com',
    payerName: '  Buyer  ',
    notificationUrl: 'https://project.supabase.co/functions/v1/mercadopago-webhook',
    publicAppUrl: 'https://app.example.com/Brique-web/',
    statementDescriptor: 'HALMEX',
  });

  const items = body.items as Array<Record<string, unknown>>;
  assert.equal(items[0].unit_price, 29.99);
  assert.equal(items[0].currency_id, 'BRL');
  assert.equal(body.external_reference, 'session-1');
  assert.equal(body.auto_return, 'approved');
  assert.equal(
    (body.back_urls as Record<string, unknown>).success,
    'https://app.example.com/Brique-web/checkout-return.html?status=success',
  );
  assert.equal((body.payer as Record<string, unknown>).name, 'Buyer');
  assert.equal((body.metadata as Record<string, unknown>).store_id, 'store-1');

  const withoutBackUrls = buildPreferenceBody({
    plan: { id: 'plan-1', name: 'Mensal', price_cents: 2999 },
    storeId: 'store-1',
    sessionId: 'session-1',
    notificationUrl: 'https://project.supabase.co/functions/v1/mercadopago-webhook',
    publicAppUrl: 'http://localhost:8080',
  });
  assert.equal(withoutBackUrls.back_urls, undefined);
  assert.equal(withoutBackUrls.auto_return, undefined);
});