import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';

import { getServiceClient } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';

function unauthorized(message = 'Unauthorized') {
  return errorResponse(message, 401);
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index++) {
    diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  }
  return diff === 0;
}

function authorized(req: Request): boolean {
  const secret = (Deno.env.get('ACADEMY_WEBHOOK_SECRET') ?? '').trim();
  const user = (Deno.env.get('KINESCOPE_WEBHOOK_USER') ?? '').trim();
  const password = (Deno.env.get('KINESCOPE_WEBHOOK_PASSWORD') ?? '').trim();

  // Fail closed: sem nenhum segredo configurado o webhook fica bloqueado.
  if (!secret && !user && !password) return false;

  if (secret) {
    const header = (req.headers.get('x-webhook-secret') ?? '').trim();
    if (!timingSafeEqual(header, secret)) return false;
  }

  if (user || password) {
    const authorization = req.headers.get('authorization') ?? '';
    if (!authorization.startsWith('Basic ')) return false;
    try {
      const decoded = atob(authorization.slice(6));
      const separator = decoded.indexOf(':');
      if (separator < 0) return false;
      const receivedUser = decoded.slice(0, separator);
      const receivedPassword = decoded.slice(separator + 1);
      if (
        !timingSafeEqual(receivedUser, user) ||
        !timingSafeEqual(receivedPassword, password)
      ) {
        return false;
      }
    } catch (_) {
      return false;
    }
  }

  return true;
}

function kinescopeStatus(raw: string): string {
  const value = raw.toLowerCase();
  if (['done', 'ready', 'finished'].includes(value)) return 'ready';
  if (['error', 'failed', 'aborted'].includes(value)) return 'failed';
  if (value === 'uploading') return 'uploading';
  return 'processing';
}

function bunnyStatus(raw: number): string {
  if (raw === 4) return 'ready';
  if (raw === 5) return 'failed';
  if (raw === 0) return 'pending';
  return 'processing';
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);
  if (!authorized(req)) return unauthorized();

  try {
    const body = await req.json().catch(() => ({}));
    const service = getServiceClient();
    const provider = String(body.provider ?? (body.VideoGuid ? 'bunny' : 'kinescope')).toLowerCase();

    let providerVideoId = '';
    let rawStatus = '';
    let duration = 0;
    let thumbnailUrl: string | null = null;
    let errorMessage: string | null = null;
    let providerMetadata: Record<string, unknown> = {};

    if (provider === 'bunny') {
      providerVideoId = String(body.VideoGuid ?? body.videoGuid ?? '');
      rawStatus = bunnyStatus(Number(body.Status ?? body.status ?? 0));
      duration = Math.round(Number(body.Length ?? body.length ?? 0));
      providerMetadata = { bunnyStatus: body.Status ?? body.status ?? null };
    } else {
      const data = body.data ?? body.payload ?? body.video ?? body;
      providerVideoId = String(data.id ?? data.video_id ?? body.id ?? body.video_id ?? '');
      const status = String(data.status ?? body.status ?? body.event ?? 'processing');
      rawStatus = kinescopeStatus(status);
      duration = Math.round(Number(data.duration ?? body.duration ?? 0));
      thumbnailUrl = data.poster?.md ?? data.poster?.original ?? data.thumbnail_url ?? null;
      errorMessage = rawStatus === 'failed' ? String(data.error ?? data.message ?? 'Falha no processamento') : null;
      providerMetadata = {
        event: body.event ?? null,
        progress: data.progress ?? null,
        providerStatus: status,
      };
    }

    if (!providerVideoId) {
      console.error('webhook without video id', body);
      return jsonResponse({ ignored: true, reason: 'missing_video_id' });
    }

    const { data: asset, error } = await service
      .from('academy_video_assets')
      .select('*')
      .eq('provider', provider)
      .eq('provider_video_id', providerVideoId)
      .maybeSingle();
    if (error) throw error;

    if (!asset) {
      return jsonResponse({ ignored: true, reason: 'asset_not_found', provider, provider_video_id: providerVideoId });
    }

    const { data: updated, error: updateError } = await service
      .from('academy_video_assets')
      .update({
        status: rawStatus,
        duration_seconds: duration || asset.duration_seconds,
        thumbnail_url: thumbnailUrl ?? asset.thumbnail_url,
        error_message: errorMessage,
        metadata: { ...(asset.metadata ?? {}), provider_metadata: providerMetadata },
      })
      .eq('id', asset.id)
      .select()
      .single();
    if (updateError) throw updateError;

    return jsonResponse({ received: true, asset: updated });
  } catch (error) {
    console.error(error);
    return errorResponse(String((error as Error)?.message ?? error), 400);
  }
});
