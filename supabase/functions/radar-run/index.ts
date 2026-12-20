import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient, requireStoreMember, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';

const ENJOEI_QUERY_ID = 'c5faa5f85fb47bf0beaa97b67d8a9189';
const ENJOEI_IMAGE_SIZE = '800x800';
const DEFAULT_OLX_RAPIDAPI_HOST = 'best-olx-brazil-scraper-free-1000-calls.p.rapidapi.com';
const DEFAULT_FACEBOOK_RAPIDAPI_HOST = 'best-facebook-scraper-free-200-calls.p.rapidapi.com';
const MERCADO_LIVRE_SEARCH_URL = 'https://api.mercadolibre.com/sites/MLB/search';
const MERCADO_LIVRE_OAUTH_URL = 'https://api.mercadolibre.com/oauth/token';

const TERM_SYNONYMS: Record<string, string[]> = {
  bicicleta: ['bicicleta', 'bicicletas', 'bike', 'bikes'],
  celular: ['celular', 'celulares', 'smartphone', 'phone'],
  iphone: ['iphone', 'apple'],
  notebook: ['notebook', 'laptop'],
  moto: ['moto', 'motocicleta', 'motorcycle'],
  tv: ['tv', 'televisao', 'televisor'],
};

const STATE_NAMES: Record<string, string> = {
  AC: 'Acre', AL: 'Alagoas', AP: 'Amapá', AM: 'Amazonas', BA: 'Bahia',
  CE: 'Ceará', DF: 'Distrito Federal', ES: 'Espírito Santo', GO: 'Goiás',
  MA: 'Maranhão', MT: 'Mato Grosso', MS: 'Mato Grosso do Sul', MG: 'Minas Gerais',
  PA: 'Pará', PB: 'Paraíba', PR: 'Paraná', PE: 'Pernambuco', PI: 'Piauí',
  RJ: 'Rio de Janeiro', RN: 'Rio Grande do Norte', RS: 'Rio Grande do Sul',
  RO: 'Rondônia', RR: 'Roraima', SC: 'Santa Catarina', SP: 'São Paulo',
  SE: 'Sergipe', TO: 'Tocantins',
};

type RadarItem = {
  external_id: string;
  title: string;
  price_cents: number;
  average_cents?: number;
  location: string;
  url: string;
  image_url: string | null;
};

type SourceOutcome = {
  source: string;
  items: RadarItem[];
  average_cents: number;
  error: string | null;
  duration_ms: number;
};

function log(event: string, data: Record<string, unknown>) {
  console.log(JSON.stringify({ event, ...data }));
}

function errorMessage(error: unknown) {
  if (error instanceof Error) return error.message;
  if (typeof error === 'string') return error;
  try {
    return JSON.stringify(error);
  } catch {
    return String(error);
  }
}

function uuid() {
  return crypto.randomUUID();
}

function normalize(value: unknown) {
  return String(value ?? '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

function text(value: unknown): string {
  if (value == null) return '';
  if (typeof value === 'string') return value.trim();
  if (typeof value === 'number' || typeof value === 'boolean') return String(value);
  if (Array.isArray(value)) return value.map(text).filter(Boolean).join(', ');
  if (typeof value === 'object') {
    const record = value as Record<string, unknown>;
    return text(
      record.name ??
        record.label ??
        record.value ??
        record.city ??
        record.municipality ??
        record.town ??
        record.state ??
        '',
    );
  }
  return '';
}

function priceCents(value: unknown) {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return Math.round(value * 100);
  }
  const raw = text(value);
  if (!raw) return 0;
  const cleaned = raw.replace(/[^\d,.-]/g, '');
  const lastComma = cleaned.lastIndexOf(',');
  const lastDot = cleaned.lastIndexOf('.');
  let normalized = cleaned;
  if (lastComma >= 0 && lastDot >= 0) {
    normalized = lastComma > lastDot
      ? cleaned.replace(/\./g, '').replace(',', '.')
      : cleaned.replace(/,/g, '');
  } else if (lastComma >= 0) {
    normalized = /,\d{3}$/.test(cleaned) ? cleaned.replace(',', '') : cleaned.replace(',', '.');
  } else if (lastDot >= 0) {
    normalized = /\.\d{3}$/.test(cleaned) ? cleaned.replace('.', '') : cleaned;
  }
  const parsed = Number(normalized);
  if (!Number.isFinite(parsed)) return 0;
  return Math.round(parsed * 100);
}

function explicitCents(value: unknown) {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.round(parsed) : 0;
}

function imageUrl(value: unknown): string | null {
  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (/^https?:\/\//i.test(trimmed)) return trimmed;
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      try {
        return imageUrl(JSON.parse(trimmed));
      } catch {
        return null;
      }
    }
    return null;
  }

  const raw = Array.isArray(value) ? value[0] : value;
  if (raw == null) return null;
  if (typeof raw === 'string') return imageUrl(raw);
  if (typeof raw !== 'object') return null;

  const record = raw as Record<string, unknown>;
  const candidate = text(
    record.image_url ??
      record.url ??
      record.uri ??
      record.src ??
      record.image ??
      record.thumbnail ??
      record.picture ??
      record.photo,
  );
  return /^https?:\/\//i.test(candidate) ? candidate : null;
}

function enjoeiPhotoUrl(photo: any) {
  const direct = imageUrl(photo);
  if (direct) return direct;
  const publicId = text(photo?.image_public_id);
  if (!publicId) return null;
  if (/^https?:\/\//i.test(publicId)) return publicId;
  if (publicId.startsWith('s3://')) {
    const path = publicId.replace(/^s3:\/\/[^/]+\//, '');
    return `https://photos.enjoei.com.br/${path}`;
  }
  return `https://photos.enjoei.com.br/public/${ENJOEI_IMAGE_SIZE}/${encodeURIComponent(publicId)}`;
}

const ACCESSORY_TERMS = [
  'capa',
  'capinha',
  'case',
  'pelicula',
  'peliculas',
  'flex',
  'conector',
  'carregador',
  'cabo',
  'fone',
  'headset',
  'bateria',
  'tela',
  'vidro',
  'suporte',
  'adaptador',
  'chip',
  'adesivo',
  'skin',
  'carcaca',
  'modulo',
  'placa',
  'alto-falante',
  'microfone',
  'teclado',
  'mouse',
  'controle',
  'joystick',
  'lente',
  'protetor',
];

const DEVICE_TERMS = [
  'iphone',
  'ipad',
  'macbook',
  'samsung',
  'galaxy',
  'xiaomi',
  'redmi',
  'poco',
  'motorola',
  'moto',
  'realme',
  'oneplus',
  'notebook',
  'playstation',
  'xbox',
  'nintendo',
  'airpods',
  'watch',
];

function isAccessoryListing(title: string, term: string) {
  const normalizedTerm = normalize(term);
  if (ACCESSORY_TERMS.some((word) => normalizedTerm.includes(word))) return false;
  if (!DEVICE_TERMS.some((word) => normalizedTerm.includes(word))) return false;
  const normalizedTitle = normalize(title);
  return ACCESSORY_TERMS.some((word) => normalizedTitle.includes(word));
}

function modelKey(title: string) {
  const value = normalize(title);
  const iphone = value.match(/iphone\s+(\d{1,2})(?:\s+(pro\s+max|pro|plus|mini|max))?/);
  if (iphone) {
    const variant = iphone[2] ? `-${iphone[2].replace(/\s+/g, '-')}` : '';
    return `iphone-${iphone[1]}${variant}`;
  }
  const galaxy = value.match(/galaxy\s+([a-z]\d{1,3}|s\d{1,2}|note\s?\d+|a\d{2,3})/);
  if (galaxy) return `galaxy-${galaxy[1].replace(/\s+/g, '')}`;
  const xiaomi = value.match(/(redmi|poco|xiaomi)\s+([a-z0-9]+)/);
  if (xiaomi) return `${xiaomi[1]}-${xiaomi[2]}`;
  const moto = value.match(/moto\s+(g|e|z)[a-z0-9]*/);
  if (moto) return moto[0].replace(/\s+/g, '-');
  const tokens = value
    .split(/[^a-z0-9]+/)
    .filter((token) => token.length >= 3 && !ACCESSORY_TERMS.includes(token))
    .slice(0, 3);
  return tokens.join('-') || value;
}

function withGroupedAverages(items: RadarItem[]) {
  const groups = new Map<string, number[]>();
  for (const item of items) {
    const key = modelKey(item.title);
    const prices = groups.get(key) ?? [];
    prices.push(item.price_cents);
    groups.set(key, prices);
  }
  return items.map((item) => {
    const prices = groups.get(modelKey(item.title)) ?? [item.price_cents];
    const average = Math.round(prices.reduce((sum, price) => sum + price, 0) / prices.length);
    return { ...item, average_cents: average };
  });
}

function titleMatchesTerm(title: string, term: string) {
  const normalizedTitle = normalize(title);
  const tokens = normalize(term)
    .split(/[^a-z0-9]+/)
    .filter((token) => token.length >= 3);
  if (!tokens.length) return true;
  const accepted = new Set<string>();
  for (const token of tokens) {
    accepted.add(token);
    for (const synonym of TERM_SYNONYMS[token] ?? []) accepted.add(synonym);
  }
  return Array.from(accepted).some((token) => normalizedTitle.includes(token));
}

function cityMatches(itemLocation: string, city: string) {
  if (!city.trim()) return true;
  const location = normalize(itemLocation);
  const wanted = normalize(city);
  if (!location || !wanted) return false;
  const first = normalize(itemLocation.split(',')[0]);
  return location.includes(wanted) || first === wanted || first.includes(wanted) || wanted.includes(first);
}

function maxPerSource() {
  const value = Number(Deno.env.get('RADAR_MAX_RESULTS') ?? 30);
  return Math.min(Math.max(Number.isFinite(value) ? value : 30, 1), 100);
}

function rapidApiKey() {
  return Deno.env.get('RAPIDAPI_KEY')?.trim() ?? '';
}

function rapidApiHost(kind: 'OLX' | 'FACEBOOK') {
  const envName = kind === 'OLX' ? 'OLX_RAPIDAPI_HOST' : 'FACEBOOK_RAPIDAPI_HOST';
  const fallback = kind === 'OLX' ? DEFAULT_OLX_RAPIDAPI_HOST : DEFAULT_FACEBOOK_RAPIDAPI_HOST;
  return Deno.env.get(envName)?.trim() || fallback;
}

function hasApifySource(actorEnv: string) {
  return Boolean(Deno.env.get('APIFY_TOKEN') && Deno.env.get(actorEnv));
}

function hasMercadoLivreSource() {
  const token = Deno.env.get('MERCADOLIVRE_ACCESS_TOKEN')?.trim() ?? '';
  const clientId = Deno.env.get('MERCADOLIVRE_CLIENT_ID')?.trim() ?? '';
  const clientSecret = Deno.env.get('MERCADOLIVRE_CLIENT_SECRET')?.trim() ?? '';
  return Boolean(token || (clientId && clientSecret));
}

function configuredSources() {
  const sources = new Set<string>(['ENJOEI']);
  if (rapidApiKey() || hasApifySource('OLX_ACTOR_ID')) sources.add('OLX');
  if (rapidApiKey() || hasApifySource('FACEBOOK_ACTOR_ID')) sources.add('FACEBOOK');
  if (hasMercadoLivreSource()) sources.add('MERCADO_LIVRE');
  return sources;
}

function isDue(search: any, now = Date.now()) {
  if (!search.last_run_at) return true;
  const last = new Date(search.last_run_at).getTime();
  if (!Number.isFinite(last)) return true;
  const frequency = Math.max(Number(search.frequency_minutes) || 30, 15);
  return last + frequency * 60_000 <= now + 15_000;
}

async function fetchJson(url: URL, options: RequestInit, timeoutMs: number) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(url, { ...options, signal: controller.signal });
    if (!response.ok) {
      const details = await response.text().catch(() => '');
      throw new Error(`HTTP ${response.status}${details ? `: ${details.slice(0, 180)}` : ''}`);
    }
    return await response.json();
  } finally {
    clearTimeout(timeout);
  }
}

async function rapidApiRequest(
  host: string,
  path: string,
  params: Record<string, string | number | undefined>,
  timeoutMs = 45_000,
) {
  const key = rapidApiKey();
  if (!key) throw new Error('RAPIDAPI_KEY não configurado no servidor.');
  const endpoint = new URL(`https://${host}${path}`);
  for (const [name, value] of Object.entries(params)) {
    if (value === undefined || value === null || value === '') continue;
    endpoint.searchParams.set(name, String(value));
  }

  log('rapidapi_request', { host, path });
  const data = await fetchJson(endpoint, {
    headers: {
      'x-rapidapi-key': key,
      'x-rapidapi-host': host,
      Accept: 'application/json',
    },
  }, timeoutMs);
  log('rapidapi_response', { host, path, ok: true });
  return data;
}

async function apifyRequest(actorId: string, input: Record<string, unknown>, limit: number) {
  const token = Deno.env.get('APIFY_TOKEN');
  if (!token) throw new Error('APIFY_TOKEN não configurado no servidor.');
  const normalizedActor = actorId.replace(/\//g, '~');
  const endpoint = new URL(
    `https://api.apify.com/v2/acts/${encodeURIComponent(normalizedActor)}/run-sync-get-dataset-items`,
  );
  endpoint.searchParams.set('token', token);

  log('apify_request', { actor: normalizedActor, limit });
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 90_000);
  try {
    const response = await fetch(endpoint, {
      method: 'POST',
      signal: controller.signal,
      headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
      body: JSON.stringify(input),
    });
    log('apify_response', { actor: normalizedActor, status: response.status });
    if (!response.ok) {
      const details = await response.text().catch(() => '');
      throw new Error(`Apify HTTP ${response.status}${details ? `: ${details.slice(0, 240)}` : ''}`);
    }
    const data = await response.json();
    if (!Array.isArray(data)) throw new Error('A Apify retornou um formato inválido.');
    return data;
  } finally {
    clearTimeout(timeout);
  }
}

let mercadoLivreTokenCache: { token: string; expiresAt: number } | null = null;

async function mercadoLivreToken(): Promise<string> {
  const direct = Deno.env.get('MERCADOLIVRE_ACCESS_TOKEN')?.trim() ?? '';
  if (direct) return direct;

  const clientId = Deno.env.get('MERCADOLIVRE_CLIENT_ID')?.trim() ?? '';
  const clientSecret = Deno.env.get('MERCADOLIVRE_CLIENT_SECRET')?.trim() ?? '';
  if (!clientId || !clientSecret) {
    throw new Error(
      'Configure MERCADOLIVRE_ACCESS_TOKEN ou MERCADOLIVRE_CLIENT_ID/SECRET no servidor.',
    );
  }

  const now = Date.now();
  if (mercadoLivreTokenCache && mercadoLivreTokenCache.expiresAt > now + 30_000) {
    return mercadoLivreTokenCache.token;
  }

  const body = new URLSearchParams({
    grant_type: 'client_credentials',
    client_id: clientId,
    client_secret: clientSecret,
  });
  const response = await fetch(MERCADO_LIVRE_OAUTH_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      Accept: 'application/json',
    },
    body: body.toString(),
  });
  const data = await response.json().catch(() => null);
  const token = text(data?.access_token);
  if (!response.ok || !token) {
    throw new Error(`Mercado Livre OAuth HTTP ${response.status}`);
  }
  const expiresIn = Number(data?.expires_in ?? 3600);
  mercadoLivreTokenCache = {
    token,
    expiresAt: now + (Number.isFinite(expiresIn) ? expiresIn : 3600) * 1000,
  };
  log('mercadolivre_token', { expires_in: expiresIn });
  return token;
}

async function fetchMercadoLivre(
  term: string,
  state: string,
  city: string,
  minPrice: number,
  maxPrice: number,
): Promise<RadarItem[]> {
  const token = await mercadoLivreToken();
  const endpoint = new URL(MERCADO_LIVRE_SEARCH_URL);
  endpoint.searchParams.set('q', term);
  endpoint.searchParams.set(
    'limit',
    String(Math.min(Math.max(maxPerSource() * 3, 20), 50)),
  );

  log('mercadolivre_request', { term, state, city });
  const json = await fetchJson(
    endpoint,
    {
      headers: {
        Authorization: `Bearer ${token}`,
        Accept: 'application/json',
      },
    },
    20_000,
  );
  log('mercadolivre_response', {
    ok: true,
    results: Array.isArray(json?.results) ? json.results.length : 0,
  });

  const rows = Array.isArray(json?.results) ? json.results : [];
  const wantedState = state.trim().toUpperCase();
  const wantedCity = normalize(city);
  const items: RadarItem[] = [];

  for (const row of rows) {
    const price = priceCents(row?.price);
    if (minPrice > 0 && price < minPrice) continue;
    if (maxPrice > 0 && price > maxPrice) continue;

    const address = row?.address ?? {};
    const uf = text(address.state_id).replace(/^BR-/, '').toUpperCase();
    const cityName = text(address.city_name);
    if (wantedState && uf && uf !== wantedState) continue;
    if (wantedCity && cityName && !normalize(cityName).includes(wantedCity)) {
      continue;
    }

    const itemUrl = text(row?.permalink);
    const title = text(row?.title);
    if (!itemUrl || !title) continue;

    items.push({
      external_id: text(row?.id) || itemUrl,
      title,
      price_cents: price,
      url: itemUrl,
      image_url: imageUrl(row?.thumbnail ?? row?.pictures?.[0]?.secure_url),
      location: [cityName, uf || text(address.state_name)]
        .filter(Boolean)
        .join(' · '),
    });
    if (items.length >= maxPerSource()) break;
  }

  return items;
}

async function fetchEnjoei(term: string, state: string, city: string): Promise<RadarItem[]> {
  const url = new URL('https://enjusearch.enjoei.com.br/graphql-search-x');
  url.searchParams.set('browser_id', uuid());
  url.searchParams.set('city', city || '');
  url.searchParams.set('experienced_seller', 'true');
  url.searchParams.set('first', String(maxPerSource()));
  url.searchParams.set('operation_name', 'searchProducts');
  url.searchParams.set('query_id', ENJOEI_QUERY_ID);
  url.searchParams.set('search_context', 'products_search');
  url.searchParams.set('search_id', uuid());
  url.searchParams.set('shipping_range', 'near_regions');
  url.searchParams.set('state', state || '');
  url.searchParams.set('term', term);

  let lastError: unknown = null;
  for (let attempt = 1; attempt <= 2; attempt++) {
    try {
      const json = await fetchJson(url, {
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126 Safari/537.36',
          Origin: 'https://www.enjoei.com.br',
          Referer: 'https://www.enjoei.com.br/',
          Accept: 'application/json',
        },
      }, 12_000);
      const edges = json?.data?.search?.products?.edges ?? [];
      return edges
        .map((edge: any) => edge?.node)
        .filter((node: any) => node?.id && node?.title?.name && Number(node?.price?.current) > 0)
        .map((node: any) => ({
          external_id: String(node.id),
          title: String(node.title.name),
          price_cents: Math.round(Number(node.price.current) * 100),
          location: [city, state].filter(Boolean).join(', '),
          url: `https://www.enjoei.com.br/p/${node.path}`,
          image_url: enjoeiPhotoUrl(node.photo ?? node.photos?.[0]),
        }));
    } catch (error) {
      lastError = error;
    }
  }
  throw lastError instanceof Error ? lastError : new Error('Falha ao consultar o Enjoei');
}

async function fetchOlxFree(term: string, state: string, city: string, minPrice: number, maxPrice: number) {
  const params: Record<string, string | number | undefined> = {
    query: term,
    sort: 'relevance',
    page: 1,
  };
  if (state.trim()) params.location = state.trim().toLowerCase();
  if (minPrice > 0) params.price_min = Math.ceil(minPrice / 100);
  if (maxPrice > 0) params.price_max = Math.floor(maxPrice / 100);

  const json = await rapidApiRequest(rapidApiHost('OLX'), '/ads/search', params);
  const results = Array.isArray(json?.results) ? json.results : [];
  return results
    .map((item: any) => {
      const municipality = text(item?.location?.municipality);
      const itemState = text(item?.location?.state);
      const location = [municipality, itemState].filter(Boolean).join(', ') ||
        text(item?.location?.text);
      const amount = Number(item?.price?.amount);
      return {
        external_id: text(item?.id ?? item?.link),
        title: text(item?.title),
        price_cents: Number.isFinite(amount) && amount > 0
          ? Math.round(amount * 100)
          : priceCents(item?.price?.text),
        location,
        url: text(item?.link),
        image_url: imageUrl(item?.images),
      } satisfies RadarItem;
    })
    .filter((item: RadarItem) => item.external_id && item.title && item.price_cents > 0)
    .filter((item: RadarItem) => cityMatches(item.location, city))
    .slice(0, maxPerSource());
}

async function fetchOlxApify(term: string, state: string, city: string, minPrice: number, maxPrice: number) {
  const actorId = Deno.env.get('OLX_ACTOR_ID');
  if (!actorId) throw new Error('Configure RAPIDAPI_KEY (grátis) ou APIFY_TOKEN + OLX_ACTOR_ID no servidor.');
  const limit = maxPerSource();
  const input: Record<string, unknown> = {
    searchQueries: [term],
    state: state.toUpperCase(),
    maxResults: limit,
    sortBy: 'relevance',
    includeBusinessOnly: false,
    enrichDetails: false,
  };
  if (minPrice > 0) input.minPrice = Math.ceil(minPrice / 100);
  if (maxPrice > 0) input.maxPrice = Math.ceil(maxPrice / 100);

  const items = await apifyRequest(actorId, input, limit);
  return items
    .map((item: any) => ({
      external_id: text(item.listingId ?? item.id ?? item.adId ?? item.ad_id ?? item.url),
      title: text(item.title ?? item.subject ?? item.name),
      price_cents: item.priceCents != null || item.price_cents != null
        ? explicitCents(item.priceCents ?? item.price_cents)
        : priceCents(item.price ?? item.priceDisplay ?? item.preco),
      location: text(item.locationDisplay ?? [item.city, item.state].filter(Boolean).join(', ')),
      url: text(item.url ?? item.link),
      image_url: imageUrl(item.thumbnailUrl ?? item.thumbnail ?? item.image ?? item.photos),
    } satisfies RadarItem))
    .filter((item: RadarItem) => item.external_id && item.title && item.price_cents > 0)
    .filter((item: RadarItem) => cityMatches(item.location, city));
}

async function fetchOlx(term: string, state: string, city: string, minPrice: number, maxPrice: number) {
  if (rapidApiKey()) return fetchOlxFree(term, state, city, minPrice, maxPrice);
  return fetchOlxApify(term, state, city, minPrice, maxPrice);
}

async function resolveFacebookLocation(service: any, city: string, state: string) {
  const key = `${normalize(city)}|${normalize(state)}`;
  const { data: cached } = await service
    .from('facebook_marketplace_locations')
    .select('location_id')
    .eq('city_key', key)
    .maybeSingle();
  if (cached?.location_id) {
    log('facebook_location_cache_hit', { city, state, location_id: cached.location_id });
    return String(cached.location_id);
  }

  const stateName = STATE_NAMES[state.toUpperCase()] ?? state;
  const query = `site:facebook.com/marketplace "${city}" "${stateName}"`;
  const searchUrl = new URL('https://search.brave.com/search');
  searchUrl.searchParams.set('q', query);
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 12_000);
  let html = '';
  try {
    const response = await fetch(searchUrl, {
      signal: controller.signal,
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126 Safari/537.36',
        Accept: 'text/html,application/xhtml+xml',
      },
    });
    if (!response.ok) throw new Error(`busca de localidade HTTP ${response.status}`);
    html = await response.text();
  } finally {
    clearTimeout(timeout);
  }

  const matches = [...html.matchAll(/facebook\.com\/marketplace\/(\d{8,})\//g)];
  const locationId = matches[0]?.[1];
  if (!locationId) {
    throw new Error(`Não foi possível localizar ${city} no Facebook Marketplace.`);
  }

  await service.from('facebook_marketplace_locations').upsert({
    city_key: key,
    city,
    state: state.toUpperCase(),
    location_id: locationId,
    resolved_at: new Date().toISOString(),
  });
  log('facebook_location_resolved', { city, state, location_id: locationId });
  return locationId;
}

function facebookCitySlug(city: string) {
  return normalize(city).replace(/[^a-z0-9]+/g, '');
}

async function facebookMarketplaceCity(service: any, city: string, state: string) {
  try {
    const locationId = await resolveFacebookLocation(service, city, state);
    return `https://www.facebook.com/marketplace/${locationId}/`;
  } catch (error) {
    const slug = facebookCitySlug(city);
    if (!slug) throw error;
    log('facebook_location_fallback', { city, slug, error: errorMessage(error) });
    return slug;
  }
}

async function fetchFacebookFree(service: any, term: string, state: string, city: string, minPrice: number, maxPrice: number) {
  const marketplaceCity = await facebookMarketplaceCity(service, city, state);
  const json = await rapidApiRequest(rapidApiHost('FACEBOOK'), '/marketplace/search', {
    query: term,
    city: marketplaceCity,
  });
  const listings = Array.isArray(json?.listings) ? json.listings : [];
  return listings
    .map((item: any) => {
      const amount = Number(item?.price?.amount);
      return {
        external_id: text(item?.id ?? item?.link),
        title: text(item?.title),
        price_cents: Number.isFinite(amount) && amount > 0
          ? Math.round(amount * 100)
          : priceCents(item?.price?.text),
        location: text(item?.location?.display ?? [item?.location?.city, item?.location?.state].filter(Boolean).join(', ')),
        url: text(item?.link),
        image_url: imageUrl(item?.image),
      } satisfies RadarItem;
    })
    .filter((item: RadarItem) => item.external_id && item.title && item.price_cents > 0)
    .filter((item: RadarItem) => item.price_cents >= minPrice || minPrice <= 0)
    .filter((item: RadarItem) => item.price_cents <= maxPrice || maxPrice <= 0)
    .filter((item: RadarItem) => cityMatches(item.location, city))
    .slice(0, maxPerSource());
}

async function fetchFacebookApify(service: any, term: string, state: string, city: string, minPrice: number, maxPrice: number) {
  const actorId = Deno.env.get('FACEBOOK_ACTOR_ID');
  if (!actorId) throw new Error('Configure RAPIDAPI_KEY (grátis) ou APIFY_TOKEN + FACEBOOK_ACTOR_ID no servidor.');
  if (!city.trim()) throw new Error('Informe a cidade para buscar no Facebook Marketplace.');

  const locationId = await resolveFacebookLocation(service, city, state);
  const marketplaceUrl = `https://www.facebook.com/marketplace/${locationId}/search/?query=${encodeURIComponent(term)}`;
  const limit = maxPerSource();
  const items = await apifyRequest(actorId, {
    startUrls: [{ url: marketplaceUrl }],
    resultsLimit: limit,
    includeListingDetails: false,
  }, limit);

  return items
    .map((item: any) => {
      const location = [
        text(item.location?.reverse_geocode?.city),
        text(item.location?.reverse_geocode?.state ?? item.location?.state),
      ].filter(Boolean).join(', ');
      const price = item.listing_price?.amount ?? item.listing_price?.amount_with_offset_in_currency ?? item.price;
      return {
        external_id: text(item.id ?? item.listingId ?? item.listingUrl),
        title: text(item.marketplace_listing_title ?? item.title),
        price_cents: item.listing_price?.amount == null && item.listing_price?.amount_with_offset_in_currency != null
          ? explicitCents(item.listing_price.amount_with_offset_in_currency)
          : priceCents(price),
        location,
        url: text(item.listingUrl ?? item.url),
        image_url: imageUrl(
          item.primary_listing_photo?.image?.uri ??
            item.primary_listing_photo?.photo_image_url ??
            item.image ??
            item.thumbnail,
        ),
      } satisfies RadarItem;
    })
    .filter((item: RadarItem) => item.external_id && item.title && item.price_cents > 0)
    .filter((item: RadarItem) => item.url.length > 0)
    .filter((item: RadarItem) => item.price_cents >= minPrice || minPrice <= 0)
    .filter((item: RadarItem) => item.price_cents <= maxPrice || maxPrice <= 0)
    .filter((item: RadarItem) => cityMatches(item.location, city));
}

async function fetchFacebook(service: any, term: string, state: string, city: string, minPrice: number, maxPrice: number) {
  if (!city.trim()) throw new Error('Informe a cidade para buscar no Facebook Marketplace.');
  if (rapidApiKey()) return fetchFacebookFree(service, term, state, city, minPrice, maxPrice);
  return fetchFacebookApify(service, term, state, city, minPrice, maxPrice);
}

async function loadSource(service: any, source: string, search: any): Promise<SourceOutcome> {
  const started = Date.now();
  try {
    const term = String(search.term ?? '').trim();
    if (!term) throw new Error('Termo de busca vazio.');
    let items: RadarItem[] = [];
    if (source === 'ENJOEI') {
      items = await fetchEnjoei(term, String(search.state ?? ''), String(search.city ?? ''));
    } else if (source === 'OLX') {
      items = await fetchOlx(
        term,
        String(search.state ?? ''),
        String(search.city ?? ''),
        Number(search.min_price_cents) || 0,
        Number(search.max_price_cents) || 0,
      );
    } else if (source === 'FACEBOOK') {
      items = await fetchFacebook(
        service,
        term,
        String(search.state ?? ''),
        String(search.city ?? ''),
        Number(search.min_price_cents) || 0,
        Number(search.max_price_cents) || 0,
      );
    } else if (source === 'MERCADO_LIVRE') {
      items = await fetchMercadoLivre(
        term,
        String(search.state ?? ''),
        String(search.city ?? ''),
        Number(search.min_price_cents) || 0,
        Number(search.max_price_cents) || 0,
      );
    } else {
      throw new Error(`Fonte ${source} não suportada.`);
    }
    items = items.filter((item) => titleMatchesTerm(item.title, term));
    items = items.filter((item) => !isAccessoryListing(item.title, term));
    items = withGroupedAverages(items);
    const average = items.length
      ? Math.round(items.reduce((sum, item) => sum + item.price_cents, 0) / items.length)
      : 0;
    const duration = Date.now() - started;
    log('source_done', {
      source,
      duration_ms: duration,
      raw_items: items.length,
      city: search.city ?? '',
      sample: items[0]?.title ?? null,
    });
    return { source, items, average_cents: average, error: null, duration_ms: duration };
  } catch (error) {
    const duration = Date.now() - started;
    const message = errorMessage(error);
    log('source_error', {
      source,
      duration_ms: duration,
      error: message.replace(/token=[^&\s]+/gi, 'token=***'),
    });
    return { source, items: [], average_cents: 0, error: message, duration_ms: duration };
  }
}

function rowsFromOutcomes(outcomes: SourceOutcome[], search: any) {
  const seen = new Set<string>();
  return outcomes.flatMap((outcome) =>
    outcome.items
      .filter((item) => {
        if (search.min_price_cents > 0 && item.price_cents < search.min_price_cents) return false;
        if (search.max_price_cents > 0 && item.price_cents > search.max_price_cents) return false;
        return true;
      })
      .filter((item) => {
        const key = `${outcome.source}|${item.external_id}`;
        if (seen.has(key)) return false;
        seen.add(key);
        return true;
      })
      .map((item) => ({
        source: outcome.source,
        external_id: item.external_id,
        title: item.title,
        description: '',
        price_cents: item.price_cents,
        average_price_cents: item.average_cents ?? outcome.average_cents,
        location: item.location || [search.city, search.state].filter(Boolean).join(', '),
        url: item.url,
        image_url: item.image_url,
        found_at: new Date().toISOString(),
      })),
  );
}

async function runSearch(service: any, search: any) {
  const startedAt = new Date().toISOString();
  const { data: run } = await service.from('search_runs').insert({
    search_id: search.id,
    store_id: search.store_id,
    status: 'RUNNING',
    started_at: startedAt,
  }).select().single();

  const requested = String(search.source ?? '').toUpperCase();
  const configured = configuredSources();
  const sources = requested === 'ALL'
    ? Array.from(configured)
    : [requested].filter((source) => source.length > 0);

  try {
    if (!sources.length) throw new Error('Nenhuma fonte configurada para esta busca.');
    const settled = await Promise.allSettled(
      sources.map((source) => loadSource(service, source, search)),
    );
    const outcomes: SourceOutcome[] = settled.map((result, index) =>
      result.status === 'fulfilled'
        ? result.value
        : {
            source: sources[index],
            items: [],
            average_cents: 0,
            error: errorMessage(result.reason),
            duration_ms: 0,
          },
    );

    const rows = rowsFromOutcomes(outcomes, search);
    const success = outcomes.filter((outcome) => !outcome.error);
    const errors = outcomes.filter((outcome) => outcome.error);
    const summary = outcomes.map((outcome) => ({
      source: outcome.source,
      status: outcome.error ? 'ERROR' : 'DONE',
      count: outcome.items.length,
      duration_ms: outcome.duration_ms,
      error: outcome.error,
    }));

    let inserted = 0;
    let updated = 0;
    if (rows.length) {
      const { data: upserted, error } = await service.rpc('radar_upsert_opportunities', {
        p_store_id: search.store_id,
        p_search_id: search.id,
        p_rows: rows,
      });
      if (error) throw new Error(`Falha ao gravar oportunidades: ${errorMessage(error)}`);
      inserted = Number(upserted?.inserted) || 0;
      updated = Number(upserted?.updated) || 0;
    }

    await service.from('radar_searches').update({ last_run_at: new Date().toISOString() }).eq('id', search.id);
    const allFailed = success.length === 0;
    const errorSummary = errors.map((outcome) => `${outcome.source}: ${outcome.error}`).join(' | ');
    if (run?.id) {
      await service.from('search_runs').update({
        status: allFailed ? 'ERROR' : 'DONE',
        finished_at: new Date().toISOString(),
        items_found: rows.length,
        error: errorSummary || null,
      }).eq('id', run.id);
    }

    if (inserted > 0) {
      await service.from('notifications').insert({
        store_id: search.store_id,
        kind: 'OPPORTUNITY',
        title: 'Novas oportunidades no radar',
        body: `${inserted} nova(s) oportunidade(s) para “${search.name}”.`,
        action_url: `/buscas-programadas/${search.id}/oportunidades`,
      });
    }

    log('radar_run_done', {
      search_id: search.id,
      requested,
      configured: Array.from(configured),
      rows: rows.length,
      inserted,
      updated,
      errors: errors.map((outcome) => outcome.source),
    });

    return {
      search_id: search.id,
      imported: rows.length,
      inserted,
      updated,
      sources: summary,
      error: allFailed ? (errorSummary || 'Todas as fontes falharam.') : (errorSummary || undefined),
    };
  } catch (error) {
    const message = errorMessage(error);
    await service.from('radar_searches').update({ last_run_at: new Date().toISOString() }).eq('id', search.id);
    if (run?.id) {
      await service.from('search_runs').update({
        status: 'ERROR',
        finished_at: new Date().toISOString(),
        error: message,
      }).eq('id', run.id);
    }
    log('radar_run_error', { search_id: search.id, error: message });
    return { search_id: search.id, imported: 0, inserted: 0, updated: 0, sources: [], error: message };
  }
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index++) {
    diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  }
  return diff === 0;
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const service = getServiceClient();
    const schedulerSecret = (req.headers.get('x-radar-secret') ?? '').trim();
    const expectedSecret = (Deno.env.get('RADAR_SCHEDULER_SECRET') ?? '').trim();
    const isScheduler = Boolean(
      expectedSecret && schedulerSecret && timingSafeEqual(schedulerSecret, expectedSecret),
    );
    const body = await req.json().catch(() => ({}));

    if (body?.action === 'sources') {
      if (!isScheduler) {
        await requireUser(req);
      }
      return jsonResponse({ sources: Array.from(configuredSources()) });
    }

    let searches: any[] = [];
    if (isScheduler) {
      const configured = configuredSources();
      const { data, error } = await service
        .from('radar_searches')
        .select('*')
        .eq('active', true)
        .is('deleted_at', null)
        .neq('mode', 'MANUAL');
      if (error) throw error;
      searches = (data ?? []).filter((search: any) => {
        const source = String(search.source ?? '').toUpperCase();
        const available = source === 'ALL'
          ? configured.size > 0
          : configured.has(source);
        return available && isDue(search);
      });
    } else {
      const user = await requireUser(req);
      const storeId = String(body.store_id ?? '');
      const searchId = String(body.search_id ?? '');
      if (!storeId) return errorResponse('store_id é obrigatório');
      await requireStoreMember(service, user.id, storeId);
      let query = service
        .from('radar_searches')
        .select('*')
        .eq('store_id', storeId)
        .is('deleted_at', null);
      if (searchId) {
        query = query.eq('id', searchId);
      } else {
        query = query.eq('active', true);
      }
      const { data, error } = await query;
      if (error) throw error;
      searches = data ?? [];
    }

    if (!searches.length) {
      return jsonResponse({
        results: [],
        message: isScheduler ? 'Nenhuma busca automática no intervalo.' : 'Nenhuma busca encontrada.',
      });
    }

    const results = [];
    for (const search of searches) results.push(await runSearch(service, search));
    return jsonResponse({ results });
  } catch (error) {
    console.error(error);
    const message = errorMessage(error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse(message, 400);
  }
});
