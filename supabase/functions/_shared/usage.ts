import { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

export async function consumeQuota(
  service: SupabaseClient,
  storeId: string,
  feature: 'searches' | 'imei' | 'ai' | 'ai_chat' | 'ai_ads' | 'listings',
  amount = 1,
): Promise<{ used: number; limit: number }> {
  const { data, error } = await service.rpc('consume_quota', {
    p_store_id: storeId,
    p_feature: feature,
    p_amount: amount,
  });
  if (error) {
    if (error.message.includes('quota exceeded')) {
      throw new Error('QUOTA_EXCEEDED');
    }
    throw new Error(error.message);
  }
  return data as { used: number; limit: number };
}
