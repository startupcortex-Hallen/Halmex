import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient, requireStoreMember, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';

type ImportItem = {
  source?: string;
  external_id?: string;
  title?: string;
  description?: string;
  price_cents?: number;
  average_price_cents?: number;
  location?: string;
  url?: string;
  image_url?: string;
  found_at?: string;
};

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const user = await requireUser(req);
    const body = await req.json();
    const storeId = String(body.store_id ?? '');
    const searchId = String(body.search_id ?? '');
    const items = Array.isArray(body.items) ? (body.items as ImportItem[]) : [];

    if (!storeId || items.length === 0) {
      return errorResponse('store_id e items são obrigatórios');
    }

    const service = getServiceClient();
    await requireStoreMember(service, user.id, storeId);

    if (searchId) {
      const { data: search } = await service
        .from('radar_searches')
        .select('id')
        .eq('id', searchId)
        .eq('store_id', storeId)
        .maybeSingle();
      if (!search) return errorResponse('Busca não encontrada', 404);
    }

    const rows = items
      .filter((item) => item.external_id && item.title && item.url)
      .map((item) => ({
        store_id: storeId,
        search_id: searchId || null,
        source: String(item.source ?? 'MANUAL').toUpperCase(),
        external_id: String(item.external_id),
        title: String(item.title),
        description: String(item.description ?? ''),
        price_cents: Number(item.price_cents ?? 0),
        average_price_cents: Number(item.average_price_cents ?? 0),
        location: String(item.location ?? ''),
        url: String(item.url),
        image_url: item.image_url ?? null,
        found_at: item.found_at ?? new Date().toISOString(),
        status: 'NEW',
      }));

    if (rows.length === 0) return errorResponse('Nenhum item válido para importar');

    const { error } = await service
      .from('opportunities')
      .upsert(rows, { onConflict: 'search_id,store_id,source,external_id' });
    if (error) throw error;

    if (searchId) {
      await service
        .from('radar_searches')
        .update({ last_run_at: new Date().toISOString() })
        .eq('id', searchId)
        .eq('store_id', storeId);
    }

    await service.from('usage_events').insert({
      store_id: storeId,
      feature: 'radar_import',
      amount: rows.length,
    });

    return jsonResponse({ imported: rows.length });
  } catch (error) {
    console.error(error);
    const message = String(error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse('Não foi possível importar oportunidades.', 500);
  }
});
