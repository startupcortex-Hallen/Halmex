import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

export async function userHasActiveSubscription(
  service: SupabaseClient,
  userId: string,
): Promise<boolean> {
  if (!userId) return false;

  const { data: memberships, error: memberError } = await service
    .from('store_members')
    .select('store_id')
    .eq('user_id', userId);
  if (memberError) throw memberError;

  let storeIds = (memberships ?? [])
    .map((row) => String((row as { store_id?: string }).store_id ?? ''))
    .filter(Boolean);

  if (storeIds.length === 0) {
    const { data: stores, error: storeError } = await service
      .from('stores')
      .select('id')
      .eq('owner_id', userId)
      .is('deleted_at', null);
    if (storeError) throw storeError;
    storeIds = (stores ?? [])
      .map((row) => String((row as { id?: string }).id ?? ''))
      .filter(Boolean);
  }

  if (storeIds.length === 0) return false;

  const { data: subscription, error: subscriptionError } = await service
    .from('subscriptions')
    .select('id')
    .in('store_id', storeIds)
    .in('status', ['active', 'trialing', 'past_due'])
    .gt('current_period_end', new Date().toISOString())
    .limit(1)
    .maybeSingle();
  if (subscriptionError) throw subscriptionError;

  return Boolean(subscription?.id);
}
