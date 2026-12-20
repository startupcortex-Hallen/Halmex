import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient } from '../_shared/auth.ts';
import { corsHeaders } from '../_shared/cors.ts';
import { userHasActiveSubscription } from '../_shared/subscriptions.ts';

function base64UrlDecode(value: string): Uint8Array {
  const normalized = value.replace(/-/g, '+').replace(/_/g, '/');
  const padded = normalized.padEnd(normalized.length + ((4 - (normalized.length % 4)) % 4), '=');
  const binary = atob(padded);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

async function verifyJwt(token: string, secret: string): Promise<Record<string, any> | null> {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [headerPart, payloadPart, signaturePart] = parts;

  try {
    const header = JSON.parse(new TextDecoder().decode(base64UrlDecode(headerPart)));
    if (header?.alg !== 'HS256') return null;

    const key = await crypto.subtle.importKey(
      'raw',
      new TextEncoder().encode(secret),
      { name: 'HMAC', hash: 'SHA-256' },
      false,
      ['verify'],
    );
    const valid = await crypto.subtle.verify(
      'HMAC',
      key,
      base64UrlDecode(signaturePart),
      new TextEncoder().encode(`${headerPart}.${payloadPart}`),
    );
    if (!valid) return null;

    const payload = JSON.parse(new TextDecoder().decode(base64UrlDecode(payloadPart)));
    if (payload.exp && Number(payload.exp) <= Math.floor(Date.now() / 1000)) return null;
    return payload;
  } catch (_) {
    return null;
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

function basicAuthorized(req: Request): boolean {
  const user = (Deno.env.get('KINESCOPE_AUTH_BASIC_USER') ?? '').trim();
  const password = (Deno.env.get('KINESCOPE_AUTH_BASIC_PASSWORD') ?? '').trim();
  if (!user && !password) return true;

  const authorization = req.headers.get('authorization') ?? '';
  if (!authorization.startsWith('Basic ')) return false;
  try {
    const decoded = atob(authorization.slice(6));
    const separator = decoded.indexOf(':');
    if (separator < 0) return false;
    const receivedUser = decoded.slice(0, separator);
    const receivedPassword = decoded.slice(separator + 1);
    return timingSafeEqual(receivedUser, user) && timingSafeEqual(receivedPassword, password);
  } catch (_) {
    return false;
  }
}

async function canWatch(
  service: SupabaseClient,
  userId: string,
  providerVideoId: string,
): Promise<boolean> {
  const { data: asset } = await service
    .from('academy_video_assets')
    .select('id,course_id,lesson_id,status')
    .eq('provider', 'kinescope')
    .eq('provider_video_id', providerVideoId)
    .neq('status', 'deleted')
    .maybeSingle();

  if (!asset?.course_id) return false;

  const { data: profile } = await service
    .from('profiles')
    .select('is_platform_admin')
    .eq('user_id', userId)
    .maybeSingle();
  if (profile?.is_platform_admin) return true;

  if (asset.lesson_id) {
    const { data: lesson } = await service
      .from('academy_lessons')
      .select('is_free_preview,is_published')
      .eq('id', asset.lesson_id)
      .maybeSingle();
    if (lesson?.is_published && lesson.is_free_preview) return true;
  }

  const { data: enrollment } = await service
    .from('academy_enrollments')
    .select('id,status,expires_at')
    .eq('user_id', userId)
    .eq('course_id', asset.course_id)
    .in('status', ['active', 'completed'])
    .maybeSingle();

  if (!enrollment) return false;
  if (enrollment.expires_at && new Date(enrollment.expires_at).getTime() <= Date.now()) {
    return false;
  }

  const { data: course } = await service
    .from('academy_courses')
    .select('is_free,price_cents')
    .eq('id', asset.course_id)
    .maybeSingle();
  if (course && !course.is_free && Number(course.price_cents ?? 0) > 0) {
    return userHasActiveSubscription(service, userId);
  }
  return true;
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return new Response('', { status: 405 });
  if (!basicAuthorized(req)) return new Response('', { status: 403 });

  const secret = (Deno.env.get('KINESCOPE_AUTH_SECRET') ?? '').trim();
  if (!secret) return new Response('', { status: 403 });

  try {
    const body = await req.json().catch(() => ({}));
    const videoId = String(body.id ?? body.video_id ?? '');
    const token = String(body.token ?? '');
    if (!videoId || !token) return new Response('', { status: 403 });

    const payload = await verifyJwt(token, secret);
    const userId = String(payload?.sub ?? '');
    if (!userId) return new Response('', { status: 403 });

    const allowed = await canWatch(getServiceClient(), userId, videoId);
    return new Response('', { status: allowed ? 200 : 403 });
  } catch (error) {
    console.error(error);
    return new Response('', { status: 403 });
  }
});
