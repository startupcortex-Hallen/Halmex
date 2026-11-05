import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient, requireStoreMember, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import { consumeQuota } from '../_shared/usage.ts';

function validLuhn(imei: string): boolean {
  if (!/^\d{15}$/.test(imei)) return false;
  let sum = 0;
  for (let index = 0; index < 15; index++) {
    let digit = Number(imei[14 - index]);
    if (index % 2 === 1) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
  }
  return sum % 10 === 0;
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const user = await requireUser(req);
    const body = await req.json();
    const storeId = String(body.store_id ?? '');
    const imei = String(body.imei ?? '').replace(/\D/g, '');

    if (!storeId || imei.length !== 15) {
      return errorResponse('IMEI deve ter 15 números.');
    }
    if (!validLuhn(imei)) {
      return jsonResponse({
        result: 'IMEI inválido: o dígito verificador não confere. Confira os 15 números antes de comprar.',
        regular: false,
        provider: 'local',
      });
    }

    const service = getServiceClient();
    await requireStoreMember(service, user.id, storeId);

    try {
      await consumeQuota(service, storeId, 'imei', 1);
    } catch (error) {
      if (String(error).includes('QUOTA_EXCEEDED')) {
        return errorResponse('Sua cota de consultas de IMEI do mês acabou.', 429);
      }
      throw error;
    }

    const token = Deno.env.get('INFOSIMPLES_TOKEN');
    let result =
      'IMEI válido no dígito verificador. A consulta oficial de restrições não está configurada neste ambiente.';
    let regular: boolean | null = null;
    let provider = 'local';
    let costCents = 0;

    if (token) {
      const response = await fetch(
        'https://api.infosimples.com/api/v2/consultas/anatel/celular-legal',
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
          body: new URLSearchParams({ token, imei, timeout: '600' }),
        },
      );
      const data = await response.json();
      if (data.code === 200 && data.data?.[0]) {
        result = String(data.data[0].resultado ?? 'Consulta concluída.');
        const lower = result.toLowerCase();
        regular = !lower.includes('impedido') && !lower.includes('restrição');
        provider = 'infosimples';
        costCents = Math.round(Number(data.header?.price ?? 0.24) * 100);
      } else {
        result = 'Não foi possível concluir a consulta oficial agora. Tente novamente.';
        provider = 'infosimples-error';
      }
    }

    await service.from('imei_queries').insert({
      store_id: storeId,
      user_id: user.id,
      imei,
      result,
      regular,
      provider,
      cost_cents: costCents,
    });

    return jsonResponse({ result, regular, provider });
  } catch (error) {
    console.error(error);
    const message = String(error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse('Não foi possível consultar o IMEI agora.', 500);
  }
});
