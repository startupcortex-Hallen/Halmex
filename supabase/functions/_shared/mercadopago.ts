const MERCADO_PAGO_API = 'https://api.mercadopago.com';

export type MercadoPagoEnvironment = 'test' | 'production';

function readEnv(name: string): string {
  try {
    if (typeof Deno !== 'undefined') {
      return Deno.env.get(name) ?? '';
    }
  } catch {
    // Deno exists but env access is not granted (unit tests outside Deno).
  }
  const nodeProcess = (
    globalThis as { process?: { env?: Record<string, string | undefined> } }
  ).process;
  return nodeProcess?.env?.[name] ?? '';
}

export interface MercadoPagoPreference {
  id: string;
  init_point?: string;
  sandbox_init_point?: string;
  [key: string]: unknown;
}

export interface MercadoPagoPayment {
  id: number | string;
  status?: string;
  status_detail?: string;
  external_reference?: string | null;
  transaction_amount?: number;
  currency_id?: string;
  live_mode?: boolean;
  payment_method_id?: string;
  preference_id?: string | null;
  date_approved?: string | null;
  date_created?: string | null;
  date_last_updated?: string | null;
  order?: { id?: string | number } | null;
  [key: string]: unknown;
}

export interface MercadoPagoPaymentSearchResult {
  results?: MercadoPagoPayment[];
  paging?: Record<string, unknown>;
}

export interface WebhookSignatureInput {
  signature: string | null;
  requestId: string | null;
  dataId: string;
  secret: string;
}

export function detectTokenEnvironment(
  token: string | null | undefined,
): MercadoPagoEnvironment | null {
  const value = (token ?? '').trim().toUpperCase();
  if (value.startsWith('TEST-')) return 'test';
  if (value.startsWith('APP_USR-')) return 'production';
  return null;
}

export function getMercadoPagoEnvironment(): MercadoPagoEnvironment {
  const configured = readEnv('MERCADOPAGO_ENV').trim().toLowerCase();
  const explicit = configured === 'production' ||
      configured === 'prod' ||
      configured === 'live'
    ? 'production'
    : configured === 'test' || configured === 'sandbox'
      ? 'test'
      : null;
  const tokenEnvironment = detectTokenEnvironment(
    readEnv('MERCADOPAGO_ACCESS_TOKEN'),
  );
  if (explicit && tokenEnvironment && explicit !== tokenEnvironment) {
    console.warn(
      `MERCADOPAGO_ENV=${configured} conflicts with the access token type; using ${tokenEnvironment}.`,
    );
  }
  return tokenEnvironment ?? explicit ?? 'test';
}

export function assertMercadoPagoEnvironment(
  environment: MercadoPagoEnvironment,
  token: string = readEnv('MERCADOPAGO_ACCESS_TOKEN'),
): void {
  const tokenEnvironment = detectTokenEnvironment(token);
  if (tokenEnvironment && tokenEnvironment !== environment) {
    throw new Error(
      `Mercado Pago environment mismatch: credentials are ${tokenEnvironment} but runtime is ${environment}.`,
    );
  }
}

export function allowsUnsignedWebhook(environment: MercadoPagoEnvironment): boolean {
  if (environment === 'test') return true;
  const flag = readEnv('MERCADOPAGO_ALLOW_UNSIGNED_WEBHOOK').trim().toLowerCase();
  return flag === 'true' || flag === '1' || flag === 'yes';
}

export function getWebhookUrlToken(): string {
  return readEnv('MERCADOPAGO_WEBHOOK_URL_TOKEN').trim();
}

export function extractUrlToken(rawUrl: string): string {
  const match = rawUrl.match(/[?&]token=([^&?#]+)/i);
  if (!match) return '';
  try {
    return decodeURIComponent(match[1]).trim();
  } catch {
    return match[1].trim();
  }
}

export function buildWebhookUrl(supabaseUrl: string): string {
  const base = supabaseUrl.replace(/\/+$/, '');
  const token = getWebhookUrlToken();
  const query = token ? `?token=${encodeURIComponent(token)}` : '';
  return `${base}/functions/v1/mercadopago-webhook${query}`;
}

export function getAccessToken(): string {
  const token = readEnv('MERCADOPAGO_ACCESS_TOKEN');
  if (!token.trim()) throw new Error('MERCADOPAGO_ACCESS_TOKEN nao configurado.');
  return token.trim();
}

export async function hmacSha256Hex(secret: string, message: string): Promise<string> {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', key, encoder.encode(message));
  return Array.from(new Uint8Array(signature))
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

export function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index++) {
    diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  }
  return diff === 0;
}

export function parseSignatureHeader(header: string | null): {
  ts: string | null;
  v1: string[];
} {
  if (!header) return { ts: null, v1: [] };
  const result: { ts: string | null; v1: string[] } = { ts: null, v1: [] };
  for (const part of header.split(',')) {
    const separator = part.indexOf('=');
    if (separator < 0) continue;
    const key = part.slice(0, separator).trim();
    const value = part.slice(separator + 1).trim();
    if (key === 'ts') result.ts = value;
    if (key === 'v1' && value) result.v1.push(value);
  }
  return result;
}

export function buildSignatureManifest(
  dataId: string,
  requestId: string | null,
  ts: string,
): string {
  return `id:${dataId};request-id:${requestId?.trim() ?? ''};ts:${ts};`;
}

export async function verifyWebhookSignature(
  input: WebhookSignatureInput & { maxAgeSeconds?: number },
): Promise<boolean> {
  if (!input.secret) return false;
  const { ts, v1 } = parseSignatureHeader(input.signature);
  if (!ts || v1.length === 0) return false;

  const timestamp = Number(ts);
  if (!Number.isFinite(timestamp) || timestamp <= 0) return false;
  const maxAge = input.maxAgeSeconds ?? 300;
  if (maxAge > 0) {
    const now = Math.floor(Date.now() / 1000);
    if (Math.abs(now - timestamp) > maxAge) return false;
  }

  const manifest = buildSignatureManifest(input.dataId, input.requestId, ts);
  const expected = await hmacSha256Hex(input.secret, manifest);
  return v1.some((candidate) => timingSafeEqual(candidate.toLowerCase(), expected));
}

export async function mercadoPagoRequest<T>(
  path: string,
  init: RequestInit = {},
): Promise<T> {
  const token = getAccessToken();
  const response = await fetch(`${MERCADO_PAGO_API}${path}`, {
    ...init,
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
      ...(init.headers ?? {}),
    },
  });

  const text = await response.text();
  let data: unknown = null;
  if (text) {
    try {
      data = JSON.parse(text);
    } catch {
      data = text;
    }
  }

  if (!response.ok) {
    const record = data as Record<string, unknown> | null;
    const message =
      record?.message ?? record?.error ?? (text || `HTTP ${response.status}`);
    throw new Error(`Mercado Pago (${response.status}): ${String(message)}`);
  }

  return data as T;
}

export function createPreference(body: Record<string, unknown>) {
  return mercadoPagoRequest<MercadoPagoPreference>('/checkout/preferences', {
    method: 'POST',
    body: JSON.stringify(body),
  });
}

export function getPayment(paymentId: string) {
  return mercadoPagoRequest<MercadoPagoPayment>(
    `/v1/payments/${encodeURIComponent(paymentId)}`,
  );
}

export function searchPayments(params: {
  externalReference?: string;
  preferenceId?: string;
  limit?: number;
}) {
  const search = new URLSearchParams();
  if (params.externalReference) {
    search.set('external_reference', params.externalReference);
  }
  if (params.preferenceId) search.set('preference_id', params.preferenceId);
  search.set('sort', 'date_created');
  search.set('criteria', 'desc');
  search.set('limit', String(Math.min(Math.max(params.limit ?? 10, 1), 50)));
  return mercadoPagoRequest<MercadoPagoPaymentSearchResult>(
    `/v1/payments/search?${search.toString()}`,
  );
}

export function refundPayment(paymentId: string, amount?: number) {
  return mercadoPagoRequest<Record<string, unknown>>(
    `/v1/payments/${encodeURIComponent(paymentId)}/refunds`,
    {
      method: 'POST',
      body: JSON.stringify(amount != null ? { amount } : {}),
    },
  );
}

export function resolveCheckoutUrl(
  environment: MercadoPagoEnvironment,
  initPoint?: string,
  sandboxInitPoint?: string,
): string | null {
  if (environment === 'test' && sandboxInitPoint) return sandboxInitPoint;
  return initPoint ?? sandboxInitPoint ?? null;
}

export function toCents(amount: number | string | null | undefined): number {
  const parsed = Number(amount ?? 0);
  if (!Number.isFinite(parsed)) return 0;
  return Math.round(parsed * 100);
}

export function toAmount(cents: number): number {
  return Number((Math.max(cents, 0) / 100).toFixed(2));
}

export function addMonths(date: Date, months: number): Date {
  const result = new Date(date.getTime());
  const desiredDay = result.getUTCDate();
  result.setUTCDate(1);
  result.setUTCMonth(result.getUTCMonth() + Math.max(months, 0));
  const lastDay = new Date(
    Date.UTC(result.getUTCFullYear(), result.getUTCMonth() + 1, 0),
  ).getUTCDate();
  result.setUTCDate(Math.min(desiredDay, lastDay));
  return result;
}

export function isHttpsUrl(value: string | null | undefined): boolean {
  if (!value) return false;
  try {
    return new URL(value).protocol === 'https:';
  } catch {
    return false;
  }
}

export function buildReturnUrl(
  publicAppUrl: string | null | undefined,
  status: 'success' | 'failure' | 'pending',
  nextPath = 'assinatura',
): string | null {
  const base = (publicAppUrl ?? '').trim();
  if (!base) return null;
  if (!isHttpsUrl(base)) return null;
  const next = nextPath && nextPath !== 'assinatura'
    ? `&next=${encodeURIComponent(nextPath)}`
    : '';
  return `${base.replace(/\/+$/, '')}/checkout-return.html?status=${status}${next}`;
}

export function mapSessionStatus(status: string | null | undefined): string {
  if (isApproved(status)) return 'approved';
  if (isRefunded(status)) return status === 'charged_back' ? 'charged_back' : 'refunded';
  if (status === 'rejected') return 'rejected';
  if (status === 'cancelled' || status === 'canceled') return 'canceled';
  if (isPending(status)) return 'pending';
  return status ?? 'unknown';
}

export interface PaymentValidationInput {
  amountCents: number;
  currency: string;
  environment: MercadoPagoEnvironment;
  liveMode: boolean;
  sessionAmountCents: number;
  sessionCurrency: string;
  sessionStoreId: string;
  allowedTestStoreId?: string | null;
  storedEnvironment?: MercadoPagoEnvironment | null;
  expectedPreferenceId?: string | null;
  paymentPreferenceId?: string | null;
}

export type PaymentValidationResult =
  | { ok: true }
  | { ok: false; reason: string };

export function validatePaymentForSession(
  input: PaymentValidationInput,
): PaymentValidationResult {
  if (input.amountCents < input.sessionAmountCents) {
    return { ok: false, reason: 'amount_mismatch' };
  }

  const currency = input.currency.trim().toUpperCase();
  const sessionCurrency = input.sessionCurrency.trim().toUpperCase();
  if (currency !== sessionCurrency) {
    return { ok: false, reason: 'currency_mismatch' };
  }

  if (
    input.storedEnvironment &&
    input.storedEnvironment !== input.environment
  ) {
    return { ok: false, reason: 'environment_mismatch' };
  }

  const expectedPreference = (input.expectedPreferenceId ?? '').trim();
  const paymentPreference = (input.paymentPreferenceId ?? '').trim();
  if (expectedPreference && paymentPreference && expectedPreference !== paymentPreference) {
    return { ok: false, reason: 'preference_mismatch' };
  }

  if (input.environment === 'production' && !input.liveMode) {
    return { ok: false, reason: 'sandbox_payment' };
  }
  if (input.environment === 'test' && input.liveMode) {
    return { ok: false, reason: 'live_payment' };
  }

  if (input.environment === 'test') {
    const allowedStores = (input.allowedTestStoreId ?? '')
      .split(',')
      .map((value) => value.trim())
      .filter(Boolean);
    if (allowedStores.length === 0) {
      return { ok: false, reason: 'test_store_not_configured' };
    }
    if (!allowedStores.includes(input.sessionStoreId)) {
      return { ok: false, reason: 'test_store_not_allowed' };
    }
  }

  return { ok: true };
}

export interface PreferencePlanInput {
  id: string;
  name: string;
  description?: string | null;
  price_cents: number;
}

export interface PreferenceBuildInput {
  plan: PreferencePlanInput;
  storeId: string;
  sessionId: string;
  payerEmail?: string | null;
  payerName?: string | null;
  notificationUrl: string;
  publicAppUrl?: string | null;
  statementDescriptor?: string | null;
  returnPath?: string;
  itemTitle?: string;
}

export function buildPreferenceBody(
  input: PreferenceBuildInput,
): Record<string, unknown> {
  const description =
    String(input.plan.description ?? '').trim().slice(0, 240) ||
    `Acesso ao plano ${input.plan.name}`;
  const brand = (input.statementDescriptor ?? 'HALMEX').trim() || 'HALMEX';

  const body: Record<string, unknown> = {
    items: [
      {
        id: input.plan.id,
        title: input.itemTitle ?? `Plano ${input.plan.name}`,
        description,
        category_id: 'services',
        quantity: 1,
        currency_id: 'BRL',
        unit_price: toAmount(Number(input.plan.price_cents)),
      },
    ],
    payer: {
      email: input.payerEmail ?? undefined,
      name: input.payerName?.trim() ? input.payerName.trim().slice(0, 120) : undefined,
    },
    external_reference: input.sessionId,
    notification_url: input.notificationUrl,
    statement_descriptor: brand.toUpperCase().slice(0, 22),
    metadata: {
      session_id: input.sessionId,
      store_id: input.storeId,
      plan_id: input.plan.id,
    },
    payment_methods: {
      installments: 12,
    },
  };

  const successUrl = buildReturnUrl(input.publicAppUrl, 'success', input.returnPath);
  const failureUrl = buildReturnUrl(input.publicAppUrl, 'failure', input.returnPath);
  const pendingUrl = buildReturnUrl(input.publicAppUrl, 'pending', input.returnPath);
  if (successUrl && failureUrl && pendingUrl) {
    body.back_urls = {
      success: successUrl,
      failure: failureUrl,
      pending: pendingUrl,
    };
    body.auto_return = 'approved';
  }

  return body;
}

export function isApproved(status: string | null | undefined): boolean {
  return status === 'approved';
}

export function isPending(status: string | null | undefined): boolean {
  return status === 'pending' || status === 'in_process' || status === 'authorized';
}

export function isRefunded(status: string | null | undefined): boolean {
  return status === 'refunded' || status === 'charged_back';
}

export function isRejected(status: string | null | undefined): boolean {
  return status === 'rejected' || status === 'cancelled' || status === 'canceled';
}

export function isFinalStatus(status: string | null | undefined): boolean {
  return isApproved(status) || isRefunded(status) || isRejected(status);
}

export function statusRank(status: string | null | undefined): number {
  if (status === 'paid') return 3;
  if (isRefunded(status)) return 4;
  if (isApproved(status)) return 3;
  if (isRejected(status)) return 2;
  if (!status) return 0;
  return 1;
}

export function shouldKeepPreviousStatus(
  previousStatus: string | null | undefined,
  incomingStatus: string | null | undefined,
): boolean {
  return statusRank(previousStatus) > statusRank(incomingStatus);
}
