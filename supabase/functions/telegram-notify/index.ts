import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';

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

  const internalSecret = (Deno.env.get('TELEGRAM_INTERNAL_SECRET') ?? '').trim();
  const provided = (req.headers.get('x-internal-secret') ?? '').trim();
  if (!internalSecret || !timingSafeEqual(provided, internalSecret)) {
    return errorResponse('Unauthorized', 401);
  }

  const token = Deno.env.get('TELEGRAM_BOT_TOKEN');
  if (!token) return errorResponse('Telegram token not configured', 500);

  try {
    const body = await req.json();
    const chatId = String(body.chat_id ?? '');
    const text = String(body.text ?? '').trim();
    if (!chatId || !text) return errorResponse('chat_id e text são obrigatórios');

    const response = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        chat_id: chatId,
        text,
        parse_mode: 'HTML',
        disable_web_page_preview: true,
      }),
    });

    const data = await response.json();
    if (!response.ok) {
      return errorResponse(data.description ?? 'Falha ao enviar mensagem', 502);
    }

    return jsonResponse({ ok: true, message_id: data.result?.message_id });
  } catch (error) {
    console.error(error);
    return errorResponse('Falha ao enviar mensagem', 500);
  }
});
