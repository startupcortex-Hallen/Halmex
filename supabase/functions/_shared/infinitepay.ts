const INFINITEPAY_API = 'https://api.checkout.infinitepay.io';
const REQUEST_TIMEOUT_MS = 10000;

function readEnv(name: string): string {
  try {
    if (typeof Deno !== 'undefined') {
      return (Deno.env.get(name) ?? '').trim();
    }
  } catch {
    // Deno exists but env access is not granted (unit tests outside Deno).
  }
  const nodeProcess = (
    globalThis as { process?: { env?: Record<string, string | undefined> } }
  ).process;
  return (nodeProcess?.env?.[name] ?? '').trim();
}

export function getInfinitepayApiKey(): string {
  return readEnv('HALMEX_INFINITEPAY_API_KEY');
}

export function getInfinitepayHandle(): string {
  return readEnv('HALMEX_INFINITEPAY_HANDLE').replace(/^\$/, '').trim();
}

export function getInfinitepayWebhookToken(): string {
  return readEnv('HALMEX_INFINITEPAY_WEBHOOK_TOKEN');
}

export function isInfinitepayConfigured(): boolean {
  return getInfinitepayApiKey().length > 0;
}

export function buildInfinitepayWebhookUrl(supabaseUrl: string): string {
  const base = supabaseUrl.replace(/\/+$/, '');
  const token = getInfinitepayWebhookToken();
  const query = token ? `?token=${encodeURIComponent(token)}` : '';
  return `${base}/functions/v1/halmex-infinitepay-webhook${query}`;
}

async function requestJson(
  path: string,
  body: Record<string, unknown>,
  apiKey: string,
): Promise<Record<string, unknown>> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);
  try {
    const response = await fetch(`${INFINITEPAY_API}${path}`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Api-Key': apiKey,
      },
      body: JSON.stringify(body),
      signal: controller.signal,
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
      const record =
        data && typeof data === 'object' ? (data as Record<string, unknown>) : null;
      const message =
        record?.message ??
        record?.error ??
        record?.detail ??
        (typeof data === 'string' && data ? data : `HTTP ${response.status}`);
      throw new Error(`InfinitePay (${response.status}): ${String(message)}`);
    }

    return data && typeof data === 'object'
      ? (data as Record<string, unknown>)
      : {};
  } finally {
    clearTimeout(timeout);
  }
}

export interface InfinitepayCustomer {
  name?: string;
  email?: string;
  phone_number?: string;
}

export interface CreateInfinitepayLinkInput {
  orderNsu: string;
  amountCents: number;
  description: string;
  customer?: InfinitepayCustomer;
  redirectUrl?: string | null;
  webhookUrl?: string | null;
  validUntil?: string | null;
  singlePayment?: boolean;
  requireDeliveryAddress?: boolean;
  pixDiscountPercent?: number;
}

export interface CreateInfinitepayLinkResult {
  checkoutUrl: string;
  raw: Record<string, unknown>;
}

export async function createInfinitepayLink(
  input: CreateInfinitepayLinkInput,
): Promise<CreateInfinitepayLinkResult> {
  const apiKey = getInfinitepayApiKey();
  if (!apiKey) throw new Error('HALMEX_INFINITEPAY_API_KEY nao configurado.');

  const handle = getInfinitepayHandle();
  const description = input.description.trim().slice(0, 200) || 'HALMEX';
  const amountCents = Math.round(Number(input.amountCents));
  if (!Number.isFinite(amountCents) || amountCents < 100) {
    throw new Error('Valor minimo da InfinitePay e R$ 1,00.');
  }

  const options: Record<string, unknown> = {
    payment_methods_enabled: ['credit_card', 'pix'],
  };
  if (input.singlePayment !== false) options.single_payment = true;
  if (input.validUntil) options.valid_until = input.validUntil;
  if (input.requireDeliveryAddress === false) {
    options.require_delivery_address = false;
  }
  const discount = Number(input.pixDiscountPercent ?? 0);
  if (Number.isFinite(discount) && discount > 0 && discount < 100) {
    options.discounts = { pix: discount };
  }

  const body: Record<string, unknown> = {
    items: [
      {
        quantity: 1,
        price: amountCents,
        description,
      },
    ],
    order_nsu: input.orderNsu,
    options,
  };
  if (handle) body.handle = handle;
  if (input.redirectUrl) body.redirect_url = input.redirectUrl;
  if (input.webhookUrl) {
    body.webhook = { url: input.webhookUrl, events: ['paid'] };
  }
  if (input.customer) {
    const customer: Record<string, string> = {};
    const name = (input.customer.name ?? '').replace(/\s+/g, ' ').trim();
    if (name.length >= 3) {
      customer.name = name.slice(0, 120);
    }
    if (input.customer.email?.trim()) customer.email = input.customer.email.trim();
    if (input.customer.phone_number?.trim()) {
      customer.phone_number = input.customer.phone_number.trim();
    }
    if (Object.keys(customer).length > 0) body.customer = customer;
  }

  const data = await requestJson('/links', body, apiKey);
  const checkoutUrl = String(
    data.checkout_url ?? data.url ?? data.link ?? data.checkoutUrl ?? '',
  ).trim();
  if (!checkoutUrl) {
    throw new Error('InfinitePay nao retornou a URL do checkout.');
  }
  let parsed: URL;
  try {
    parsed = new URL(checkoutUrl);
  } catch {
    throw new Error('InfinitePay retornou uma URL de checkout invalida.');
  }
  if (parsed.protocol !== 'https:') {
    throw new Error('InfinitePay retornou uma URL de checkout sem HTTPS.');
  }

  return { checkoutUrl, raw: data };
}

export function isInfinitepayPaymentConfirmed(
  check: Pick<InfinitepayPaymentCheckResult, 'success' | 'paid' | 'amountCents'>,
  expectedAmountCents: number,
): boolean {
  const expected = Number(expectedAmountCents);
  return (
    check.success === true &&
    check.paid === true &&
    Number.isFinite(expected) &&
    expected > 0 &&
    Number.isFinite(check.amountCents) &&
    check.amountCents === expected
  );
}

export interface InfinitepayPaymentCheckInput {
  orderNsu: string;
  transactionNsu: string;
  slug: string;
}

export interface InfinitepayPaymentCheckResult {
  success: boolean;
  paid: boolean;
  amountCents: number;
  paidAmountCents: number;
  installments: number | null;
  captureMethod: string | null;
  raw: Record<string, unknown>;
}

export async function checkInfinitepayPayment(
  input: InfinitepayPaymentCheckInput,
): Promise<InfinitepayPaymentCheckResult> {
  const apiKey = getInfinitepayApiKey();
  if (!apiKey) throw new Error('HALMEX_INFINITEPAY_API_KEY nao configurado.');
  const handle = getInfinitepayHandle();

  const body: Record<string, unknown> = {
    order_nsu: input.orderNsu,
    transaction_nsu: input.transactionNsu,
    slug: input.slug,
  };
  if (handle) body.handle = handle;

  const data = await requestJson('/payment_check', body, apiKey);
  const amount = Number(data.amount ?? 0);
  const paidAmount = Number(data.paid_amount ?? 0);
  const installments = Number(data.installments ?? 0);

  return {
    success: data.success === true,
    paid: data.paid === true,
    amountCents: Number.isFinite(amount) ? Math.round(amount) : 0,
    paidAmountCents: Number.isFinite(paidAmount) ? Math.round(paidAmount) : 0,
    installments: Number.isFinite(installments) && installments > 0
      ? Math.round(installments)
      : null,
    captureMethod:
      typeof data.capture_method === 'string' && data.capture_method.trim()
        ? data.capture_method.trim()
        : null,
    raw: data,
  };
}
