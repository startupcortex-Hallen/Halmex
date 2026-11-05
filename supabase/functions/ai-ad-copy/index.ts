import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient, requireStoreMember, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { adPrompt, fallbackAdCopy, generateGemini } from '../_shared/gemini.ts';
import { consumeQuota } from '../_shared/usage.ts';

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const user = await requireUser(req);
    const body = await req.json();
    const storeId = String(body.store_id ?? '');
    const product = String(body.product ?? '').trim();
    const condition = String(body.condition ?? 'Usado').trim();
    const price = String(body.price ?? '').trim();
    const platform = String(body.platform ?? 'OLX').trim();
    const details = String(body.details ?? '').trim();

    if (!storeId || !product || !price) {
      return errorResponse('store_id, product e price são obrigatórios');
    }

    const service = getServiceClient();
    await requireStoreMember(service, user.id, storeId);

    try {
      await consumeQuota(service, storeId, 'ai_ads', 1);
    } catch (error) {
      if (String(error).includes('QUOTA_EXCEEDED')) {
        return errorResponse('Sua cota de IA do mês acabou. Faça upgrade para continuar.', 429);
      }
      throw error;
    }

    const input = { product, condition, price, platform, details };
    const result = (await generateGemini(adPrompt(input), 0.7)) ?? fallbackAdCopy(input);

    await service.from('ai_generations').insert({
      store_id: storeId,
      product,
      platform,
      content: result.content,
    });

    await service.from('ai_usage').insert({
      store_id: storeId,
      feature: 'ad_copy',
      model: result.model,
      input_tokens: result.inputTokens,
      output_tokens: result.outputTokens,
      cost_cents: 0,
    });

    return jsonResponse({
      content: result.content,
      model: result.model,
      fallback: result.fallback,
    });
  } catch (error) {
    console.error(error);
    const message = String(error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse('Não foi possível gerar o anúncio agora.', 500);
  }
});
