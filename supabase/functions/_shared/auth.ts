import { createClient, SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

export function getServiceClient(): SupabaseClient {
  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) throw new Error('Supabase service credentials are not configured');
  return createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export function getUserClient(req: Request): SupabaseClient {
  const url = Deno.env.get('SUPABASE_URL');
  const anon = Deno.env.get('SUPABASE_ANON_KEY') ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY');
  const authorization = req.headers.get('Authorization');
  if (!url || !anon) throw new Error('Supabase public credentials are not configured');
  return createClient(url, anon, {
    global: { headers: authorization ? { Authorization: authorization } : {} },
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export async function requireUser(req: Request) {
  const client = getUserClient(req);
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) throw new Error('Unauthorized');
  return data.user;
}

export async function requireStoreMember(
  service: SupabaseClient,
  userId: string,
  storeId: string,
): Promise<void> {
  const { data: member, error } = await service
    .from('store_members')
    .select('role')
    .eq('store_id', storeId)
    .eq('user_id', userId)
    .maybeSingle();

  if (!error && member) return;

  const { data: store } = await service
    .from('stores')
    .select('owner_id')
    .eq('id', storeId)
    .maybeSingle();

  if (store?.owner_id === userId) return;
  throw new Error('Forbidden');
}
