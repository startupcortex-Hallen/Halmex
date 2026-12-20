import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient, getUserClient } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';

function errorMessage(error: unknown): string {
  if (error instanceof Error) return error.message;
  if (error && typeof error === 'object' && 'message' in error) {
    return String((error as { message?: unknown }).message ?? '');
  }
  return String(error);
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  const authorization = req.headers.get('Authorization');
  if (!authorization) return errorResponse('Unauthorized', 401);

  try {
    const userClient = getUserClient(req);
    const { data: userData, error: userError } = await userClient.auth.getUser();
    const user = userData.user;
    if (userError || !user) return errorResponse('Unauthorized', 401);

    let body: Record<string, unknown> = {};
    try {
      const parsed = await req.json();
      if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
        body = parsed as Record<string, unknown>;
      }
    } catch {
      throw new Error('invalid_body');
    }

    const action = String(body.action ?? '').trim().toLowerCase();
    if (action !== 'cleanup') {
      return errorResponse('Acao invalida.', 400);
    }

    const createdAt = new Date(user.created_at).getTime();
    if (!Number.isFinite(createdAt) || Date.now() - createdAt > 15 * 60 * 1000) {
      return errorResponse(
        'A conta nao pode mais ser removida automaticamente.',
        409,
      );
    }

    const service = getServiceClient();
    const [members, stores, redemptions, subscriptions] = await Promise.all([
      service
        .from('store_members')
        .select('store_id', { count: 'exact', head: true })
        .eq('user_id', user.id),
      service
        .from('stores')
        .select('id', { count: 'exact', head: true })
        .eq('owner_id', user.id),
      service
        .from('coupon_redemptions')
        .select('id', { count: 'exact', head: true })
        .eq('user_id', user.id),
      service
        .from('store_members')
        .select('store_id', { count: 'exact', head: true })
        .eq('user_id', user.id),
    ]);
    if (members.error) throw members.error;
    if (stores.error) throw stores.error;
    if (redemptions.error) throw redemptions.error;
    if (subscriptions.error) throw subscriptions.error;

    if (
      (members.count ?? 0) > 0 ||
      (stores.count ?? 0) > 0 ||
      (redemptions.count ?? 0) > 0 ||
      (subscriptions.count ?? 0) > 0
    ) {
      return errorResponse(
        'A conta ja possui loja ou acesso provisionado.',
        409,
      );
    }

    const { error: deleteError } = await service.auth.admin.deleteUser(user.id);
    if (deleteError) throw deleteError;
    return jsonResponse({ ok: true });
  } catch (error) {
    const message = errorMessage(error);
    if (message === 'invalid_body') return errorResponse('Corpo invalido.', 400);
    console.error('coupon-signup error', message);
    if (/Unauthorized/i.test(message)) return errorResponse('Unauthorized', 401);
    return errorResponse('Falha ao processar a solicitacao.', 500);
  }
});
