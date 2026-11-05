import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient, requireStoreMember, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { assistantPrompt, fallbackAssistantReply, generateGemini } from '../_shared/gemini.ts';
import { consumeQuota } from '../_shared/usage.ts';

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const user = await requireUser(req);
    const body = await req.json();
    const storeId = String(body.store_id ?? '');
    const message = String(body.message ?? '').trim();
    if (!storeId || !message) return errorResponse('store_id e message são obrigatórios');

    const service = getServiceClient();
    await requireStoreMember(service, user.id, storeId);

    try {
      await consumeQuota(service, storeId, 'ai_chat', 1);
    } catch (error) {
      if (String(error).includes('QUOTA_EXCEEDED')) {
        return errorResponse('Sua cota de IA do mês acabou. Faça upgrade para continuar.', 429);
      }
      throw error;
    }

    const { data: history } = await service
      .from('ai_messages')
      .select('role, content, created_at')
      .eq('store_id', storeId)
      .order('created_at', { ascending: false })
      .limit(8);

    const ordered = (history ?? []).reverse().map((item) => ({
      role: String(item.role),
      content: String(item.content),
    }));

    const result =
      (await generateGemini(assistantPrompt(message, ordered), 0.6)) ??
      fallbackAssistantReply(message);

    await service.from('ai_messages').insert([
      { store_id: storeId, user_id: user.id, role: 'user', content: message },
      { store_id: storeId, user_id: user.id, role: 'assistant', content: result.content },
    ]);

    await service.from('ai_usage').insert({
      store_id: storeId,
      feature: 'assistant',
      model: result.model,
      input_tokens: result.inputTokens,
      output_tokens: result.outputTokens,
      cost_cents: 0,
    });

    return jsonResponse({
      id: crypto.randomUUID(),
      content: result.content,
      model: result.model,
      fallback: result.fallback,
    });
  } catch (error) {
    console.error(error);
    const message = String(error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse('Não foi possível responder agora.', 500);
  }
});
