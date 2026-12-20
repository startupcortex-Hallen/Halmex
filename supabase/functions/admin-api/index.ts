import { serve } from 'https://deno.land/std@0.224.0/http/server.ts';
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

import { getServiceClient, getUserClient, requireUser } from '../_shared/auth.ts';
import { corsHeaders, errorResponse, jsonResponse } from '../_shared/cors.ts';
import {
  getMercadoPagoEnvironment,
  refundPayment as refundMercadoPagoPayment,
} from '../_shared/mercadopago.ts';

const ALLOWED_ROLES = ['owner', 'manager', 'seller', 'finance'];

type Payload = Record<string, any>;

async function requireAdmin(req: Request) {
  const user = await requireUser(req);
  const service = getServiceClient();
  const { data, error } = await service
    .from('profiles')
    .select('is_platform_admin')
    .eq('user_id', user.id)
    .maybeSingle();
  if (error || !data?.is_platform_admin) throw new Error('Forbidden');
  return { user, service };
}

async function logAction(
  service: SupabaseClient,
  req: Request,
  actorId: string,
  action: string,
  entity: string,
  entityId: string | null,
  before: unknown,
  after: unknown,
  storeId?: string | null,
) {
  try {
    await service.from('audit_logs').insert({
      store_id: storeId ?? null,
      user_id: actorId,
      action,
      entity,
      entity_id: entityId,
      before: before ?? null,
      after: after ?? null,
      ip: req.headers.get('x-forwarded-for') ?? req.headers.get('cf-connecting-ip'),
      user_agent: req.headers.get('user-agent'),
    });
  } catch (error) {
    console.error('audit error', error);
  }
}

function slugify(value: string): string {
  const base = value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return base || 'minha-loja';
}

async function uniqueSlug(service: SupabaseClient, name: string): Promise<string> {
  const base = slugify(name);
  for (let attempt = 0; attempt < 20; attempt++) {
    const candidate = attempt === 0 ? base : `${base}-${Math.random().toString(36).slice(2, 7)}`;
    const { data } = await service.from('stores').select('id').eq('slug', candidate).maybeSingle();
    if (!data) return candidate;
  }
  return `${base}-${Date.now()}`;
}

async function getTrialPlan(service: SupabaseClient) {
  const { data } = await service.from('plans').select('*').eq('slug', 'trial').maybeSingle();
  return data;
}

async function createStoreForOwner(
  service: SupabaseClient,
  ownerId: string,
  payload: Payload,
) {
  const name = String(payload.name ?? 'Minha loja').trim();
  const slug = payload.slug ? slugify(String(payload.slug)) : await uniqueSlug(service, name);
  const { data: store, error } = await service
    .from('stores')
    .insert({
      owner_id: ownerId,
      name,
      slug,
      owner_name: String(payload.owner_name ?? name),
      description: String(payload.description ?? ''),
      whatsapp: payload.whatsapp ?? null,
      phone: payload.phone ?? null,
      city: payload.city ?? null,
      state: payload.state ?? null,
      is_public: Boolean(payload.is_public ?? false),
      plan_slug: 'trial',
      plan_name: 'Trial',
    })
    .select()
    .single();
  if (error) throw error;

  await service.from('store_members').insert({ store_id: store.id, user_id: ownerId, role: 'owner' });
  const trial = await getTrialPlan(service);
  await service.from('subscriptions').insert({
    store_id: store.id,
    plan_id: trial?.id ?? null,
    status: 'trialing',
    current_period_end: new Date(Date.now() + 3 * 86400000).toISOString(),
    trial_ends_at: new Date(Date.now() + 3 * 86400000).toISOString(),
    provider: 'trial',
  });
  return store;
}

async function adminOverview(req: Request) {
  const client = getUserClient(req);
  const { data, error } = await client.rpc('admin_overview');
  if (error) throw error;
  return data;
}

async function listUsers(service: SupabaseClient, payload: Payload) {
  const page = Math.max(Number(payload.page ?? 1), 1);
  const perPage = Math.min(Math.max(Number(payload.per_page ?? 50), 1), 200);
  const { data, error } = await (service.auth.admin as any).listUsers({ page, perPage });
  if (error) throw error;
  const authUsers = data?.users ?? [];

  const { data: profiles } = await service.from('profiles').select('*');
  const { data: stores } = await service.from('stores').select('id, owner_id, name, plan_slug, plan_name, deleted_at');
  const profileMap = new Map((profiles ?? []).map((item: any) => [item.user_id, item]));
  const storesByOwner = new Map<string, any[]>();
  for (const store of stores ?? []) {
    const list = storesByOwner.get(store.owner_id) ?? [];
    list.push(store);
    storesByOwner.set(store.owner_id, list);
  }

  const search = String(payload.search ?? '').trim().toLowerCase();
  const role = String(payload.role ?? 'all');
  const users = authUsers
    .map((authUser: any) => {
      const profile = profileMap.get(authUser.id) ?? {};
      return {
        id: authUser.id,
        email: authUser.email ?? profile.email ?? '',
        name: profile.name ?? authUser.user_metadata?.name ?? '',
        phone: profile.phone ?? null,
        role: profile.role ?? 'owner',
        is_platform_admin: Boolean(profile.is_platform_admin),
        created_at: authUser.created_at,
        last_sign_in_at: authUser.last_sign_in_at ?? null,
        banned_until: authUser.banned_until ?? null,
        email_confirmed_at: authUser.email_confirmed_at ?? null,
        stores: storesByOwner.get(authUser.id) ?? [],
      };
    })
    .filter((user: any) => {
      if (role === 'admin' && !user.is_platform_admin) return false;
      if (role === 'user' && user.is_platform_admin) return false;
      if (!search) return true;
      return (
        String(user.name).toLowerCase().includes(search) ||
        String(user.email).toLowerCase().includes(search) ||
        String(user.phone ?? '').toLowerCase().includes(search)
      );
    });

  return { users, page, per_page: perPage, has_more: authUsers.length === perPage };
}

async function listStores(service: SupabaseClient, payload: Payload) {
  const search = String(payload.search ?? '').trim().toLowerCase();
  const filter = String(payload.filter ?? 'all');
  const { data: stores, error } = await service
    .from('stores')
    .select('*')
    .order('created_at', { ascending: false });
  if (error) throw error;
  const { data: profiles } = await service.from('profiles').select('user_id,name,email');
  const { data: subscriptions } = await service.from('subscriptions').select('*').order('created_at', { ascending: false });
  const profileMap = new Map((profiles ?? []).map((item: any) => [item.user_id, item]));
  const subscriptionMap = new Map<string, any>();
  for (const sub of subscriptions ?? []) {
    if (!subscriptionMap.has(sub.store_id)) subscriptionMap.set(sub.store_id, sub);
  }
  return (stores ?? [])
    .map((store: any) => ({
      ...store,
      owner: profileMap.get(store.owner_id) ?? null,
      subscription: subscriptionMap.get(store.id) ?? null,
    }))
    .filter((store: any) => {
      if (filter === 'active' && store.deleted_at) return false;
      if (filter === 'deleted' && !store.deleted_at) return false;
      if (filter === 'public' && !store.is_public) return false;
      if (!search) return true;
      return (
        String(store.name).toLowerCase().includes(search) ||
        String(store.slug).toLowerCase().includes(search) ||
        String(store.owner?.name ?? '').toLowerCase().includes(search) ||
        String(store.owner?.email ?? '').toLowerCase().includes(search)
      );
    });
}

async function getStoreDetail(service: SupabaseClient, storeId: string) {
  const { data: store, error } = await service.from('stores').select('*').eq('id', storeId).maybeSingle();
  if (error || !store) throw new Error('store not found');
  const { data: members } = await service
    .from('store_members')
    .select('*')
    .eq('store_id', storeId);
  const userIds = (members ?? []).map((member: any) => member.user_id);
  const { data: profiles } = userIds.length
    ? await service.from('profiles').select('user_id,name,email,phone,is_platform_admin').in('user_id', userIds)
    : { data: [] };
  const profileMap = new Map((profiles ?? []).map((item: any) => [item.user_id, item]));
  const { data: subscription } = await service
    .from('subscriptions')
    .select('*')
    .eq('store_id', storeId)
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  const { data: payments } = await service
    .from('payments')
    .select('*')
    .eq('store_id', storeId)
    .order('created_at', { ascending: false })
    .limit(20);
  const { data: usage } = await service
    .from('usage_counters')
    .select('*')
    .eq('store_id', storeId)
    .order('period_start', { ascending: false });
  return {
    store,
    members: (members ?? []).map((member: any) => ({ ...member, profile: profileMap.get(member.user_id) ?? null })),
    subscription: subscription ?? null,
    payments: payments ?? [],
    usage: usage ?? [],
  };
}

async function listPlans(service: SupabaseClient) {
  const { data, error } = await service.from('plans').select('*').order('sort_order');
  if (error) throw error;
  return data ?? [];
}

async function listSubscriptions(service: SupabaseClient, payload: Payload) {
  const status = String(payload.status ?? 'all');
  const search = String(payload.search ?? '').trim().toLowerCase();
  const { data: subs, error } = await service
    .from('subscriptions')
    .select('*')
    .order('created_at', { ascending: false });
  if (error) throw error;
  const { data: stores } = await service.from('stores').select('id,name,slug,owner_id');
  const { data: plans } = await service.from('plans').select('id,slug,name,price_cents,cycle_months');
  const storeMap = new Map((stores ?? []).map((item: any) => [item.id, item]));
  const planMap = new Map((plans ?? []).map((item: any) => [item.id, item]));
  return (subs ?? [])
    .map((sub: any) => ({
      ...sub,
      store: storeMap.get(sub.store_id) ?? null,
      plan: planMap.get(sub.plan_id) ?? null,
    }))
    .filter((sub: any) => {
      if (status !== 'all' && sub.status !== status) return false;
      if (!search) return true;
      return (
        String(sub.store?.name ?? '').toLowerCase().includes(search) ||
        String(sub.store?.slug ?? '').toLowerCase().includes(search) ||
        String(sub.plan?.name ?? '').toLowerCase().includes(search)
      );
    });
}

async function listPayments(service: SupabaseClient, payload: Payload) {
  const status = String(payload.status ?? 'all');
  const { data: payments, error } = await service
    .from('payments')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(300);
  if (error) throw error;
  const { data: stores } = await service.from('stores').select('id,name,slug');
  const storeMap = new Map((stores ?? []).map((item: any) => [item.id, item]));
  return (payments ?? [])
    .map((payment: any) => ({ ...payment, store: storeMap.get(payment.store_id) ?? null }))
    .filter((payment: any) => status === 'all' || payment.status === status);
}

async function listUsage(service: SupabaseClient, payload: Payload) {
  const search = String(payload.search ?? '').trim().toLowerCase();
  const { data: stores } = await service.from('stores').select('id,name,slug,plan_name').order('name');
  const { data: counters } = await service
    .from('usage_counters')
    .select('*')
    .order('period_start', { ascending: false })
    .limit(500);
  const storeMap = new Map((stores ?? []).map((item: any) => [item.id, item]));
  return (counters ?? [])
    .map((counter: any) => ({ ...counter, store: storeMap.get(counter.store_id) ?? null }))
    .filter((counter: any) => {
      if (!search) return true;
      return (
        String(counter.store?.name ?? '').toLowerCase().includes(search) ||
        String(counter.feature).toLowerCase().includes(search)
      );
    });
}

async function listAudit(service: SupabaseClient, payload: Payload) {
  const search = String(payload.search ?? '').trim().toLowerCase();
  const { data, error } = await service
    .from('audit_logs')
    .select('*')
    .order('created_at', { ascending: false })
    .limit(300);
  if (error) throw error;
  return (data ?? []).filter((entry: any) => {
    if (!search) return true;
    return (
      String(entry.action).toLowerCase().includes(search) ||
      String(entry.entity).toLowerCase().includes(search) ||
      String(entry.user_id ?? '').toLowerCase().includes(search)
    );
  });
}

async function integrationsStatus(service: SupabaseClient) {
  const { data: plans } = await service.from('plans').select('checkout_url,kiwify_offer_id');
  return {
    kiwify_configured: (plans ?? []).some((plan: any) => Boolean(plan.checkout_url)),
    gemini_configured: Boolean(Deno.env.get('GEMINI_API_KEY')),
    infosimples_configured: Boolean(Deno.env.get('INFOSIMPLES_TOKEN')),
    telegram_configured: Boolean(Deno.env.get('TELEGRAM_BOT_TOKEN')),
    telegram_secret_configured: Boolean(Deno.env.get('TELEGRAM_INTERNAL_SECRET')),
    kiwiify_webhook_configured: Boolean(Deno.env.get('KIWIFY_WEBHOOK_TOKEN')),
    mercadopago_configured: Boolean(Deno.env.get('MERCADOPAGO_ACCESS_TOKEN')),
    mercadopago_webhook_configured: Boolean(
      Deno.env.get('MERCADOPAGO_WEBHOOK_SECRET') ||
        Deno.env.get('MERCADOPAGO_WEBHOOK_URL_TOKEN'),
    ),
    mercadopago_test_store_configured: Boolean(Deno.env.get('MERCADOPAGO_TEST_STORE_ID')),
    mercadopago_env: getMercadoPagoEnvironment(),
    rapidapi_configured: Boolean(Deno.env.get('RAPIDAPI_KEY')),
    apify_configured: Boolean(Deno.env.get('APIFY_TOKEN')),
    mercadolivre_configured: Boolean(Deno.env.get('MERCADOLIVRE_ACCESS_TOKEN')) ||
      Boolean(Deno.env.get('MERCADOLIVRE_CLIENT_ID') && Deno.env.get('MERCADOLIVRE_CLIENT_SECRET')),
    olx_configured: Boolean(Deno.env.get('RAPIDAPI_KEY')) ||
      Boolean(Deno.env.get('APIFY_TOKEN') && Deno.env.get('OLX_ACTOR_ID')),
    facebook_configured: Boolean(Deno.env.get('RAPIDAPI_KEY')) ||
      Boolean(Deno.env.get('APIFY_TOKEN') && Deno.env.get('FACEBOOK_ACTOR_ID')),
    serpapi_configured: Boolean(Deno.env.get('SERPAPI_KEY')),
    supabase_storage: true,
  };
}

async function handleAction(req: Request, action: string, payload: Payload) {
  const { user, service } = await requireAdmin(req);

  switch (action) {
    case 'overview':
      return adminOverview(req);
    case 'users.list':
      return listUsers(service, payload);
    case 'users.create': {
      const email = String(payload.email ?? '').trim().toLowerCase();
      const password = String(payload.password ?? '');
      const name = String(payload.name ?? '').trim();
      if (!email || !password || password.length < 6) throw new Error('email e senha (mín. 6) são obrigatórios');
      const { data, error } = await (service.auth.admin as any).createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: { name },
      });
      if (error) throw error;
      await service.from('profiles').upsert({
        user_id: data.user.id,
        name,
        email,
        phone: payload.phone ?? null,
        role: ALLOWED_ROLES.includes(payload.role) ? payload.role : 'owner',
        is_platform_admin: Boolean(payload.is_platform_admin),
      }, { onConflict: 'user_id' });
      let store = null;
      if (payload.store_name) {
        store = await createStoreForOwner(service, data.user.id, {
          name: payload.store_name,
          owner_name: name,
        });
      }
      await logAction(service, req, user.id, 'create', 'user', data.user.id, null, { email, name, store_id: store?.id });
      return { user: { id: data.user.id, email, name }, store };
    }
    case 'users.update': {
      const userId = String(payload.user_id ?? '');
      if (!userId) throw new Error('user_id é obrigatório');
      const { data: before } = await service.from('profiles').select('*').eq('user_id', userId).maybeSingle();

      if (userId === user.id && payload.is_platform_admin === false) {
        throw new Error('Você não pode remover seu próprio acesso de administrador.');
      }
      if (before?.is_platform_admin && payload.is_platform_admin === false) {
        const { count } = await service
          .from('profiles')
          .select('*', { count: 'exact', head: true })
          .eq('is_platform_admin', true);
        if ((count ?? 0) <= 1) throw new Error('A plataforma precisa de pelo menos um administrador.');
      }

      const authUpdate: Record<string, any> = {};
      if (payload.email) authUpdate.email = String(payload.email).trim().toLowerCase();
      if (payload.password) {
        if (String(payload.password).length < 6) throw new Error('A senha precisa ter pelo menos 6 caracteres.');
        authUpdate.password = String(payload.password);
      }
      if (payload.banned !== undefined) {
        authUpdate.ban_duration = payload.banned ? '876000h' : 'none';
      }
      if (Object.keys(authUpdate).length) {
        const { error } = await (service.auth.admin as any).updateUserById(userId, authUpdate);
        if (error) throw error;
      }

      const profileUpdate: Record<string, any> = {};
      if (payload.name !== undefined) profileUpdate.name = String(payload.name).trim();
      if (payload.phone !== undefined) profileUpdate.phone = payload.phone;
      if (payload.role !== undefined && ALLOWED_ROLES.includes(payload.role)) profileUpdate.role = payload.role;
      if (payload.is_platform_admin !== undefined) profileUpdate.is_platform_admin = Boolean(payload.is_platform_admin);
      if (Object.keys(profileUpdate).length) {
        const { error } = await service.from('profiles').update(profileUpdate).eq('user_id', userId);
        if (error) throw error;
      }
      await logAction(service, req, user.id, 'update', 'user', userId, before, profileUpdate);
      return { ok: true };
    }
    case 'users.delete': {
      const userId = String(payload.user_id ?? '');
      if (!userId) throw new Error('user_id é obrigatório');
      if (userId === user.id) throw new Error('Você não pode excluir sua própria conta.');
      const { data: before } = await service.from('profiles').select('*').eq('user_id', userId).maybeSingle();
      if (before?.is_platform_admin) {
        const { count } = await service
          .from('profiles')
          .select('*', { count: 'exact', head: true })
          .eq('is_platform_admin', true);
        if ((count ?? 0) <= 1) throw new Error('A plataforma precisa de pelo menos um administrador.');
      }
      const { error } = await (service.auth.admin as any).deleteUser(userId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'user', userId, before, null);
      return { ok: true };
    }
    case 'users.reset': {
      const email = String(payload.email ?? '').trim().toLowerCase();
      if (!email) throw new Error('email é obrigatório');
      const { data, error } = await (service.auth.admin as any).generateLink({ type: 'recovery', email });
      if (error) throw error;
      return { action_link: data?.properties?.action_link ?? null };
    }
    case 'stores.list':
      return listStores(service, payload);
    case 'stores.get':
      return getStoreDetail(service, String(payload.store_id ?? ''));
    case 'stores.create': {
      const ownerId = String(payload.owner_id ?? '');
      if (!ownerId) throw new Error('owner_id é obrigatório');
      const store = await createStoreForOwner(service, ownerId, payload);
      await logAction(service, req, user.id, 'create', 'store', store.id, null, store, store.id);
      return store;
    }
    case 'stores.update': {
      const storeId = String(payload.store_id ?? '');
      if (!storeId) throw new Error('store_id é obrigatório');
      const { data: before } = await service.from('stores').select('*').eq('id', storeId).maybeSingle();
      const allowed = [
        'name', 'slug', 'owner_name', 'description', 'whatsapp', 'phone', 'city', 'state',
        'zip_code', 'street', 'address_number', 'address_complement', 'neighborhood',
        'is_public', 'primary_color', 'store_title', 'bio', 'storefront_theme',
        'cta_color_preset', 'sync_products', 'bank_name', 'pix_key_type', 'pix_key',
        'pix_receiver_name', 'pix_receiver_city', 'document_emitter_name', 'document_emitter_document',
      ];
      const update: Record<string, any> = {};
      for (const key of allowed) if (payload[key] !== undefined) update[key] = payload[key];
      if (payload.slug) update.slug = slugify(String(payload.slug));
      const { data, error } = await service.from('stores').update(update).eq('id', storeId).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'store', storeId, before, data, storeId);
      return data;
    }
    case 'stores.delete':
    case 'stores.restore': {
      const storeId = String(payload.store_id ?? '');
      if (!storeId) throw new Error('store_id é obrigatório');
      const restore = action === 'stores.restore';
      const { data, error } = await service
        .from('stores')
        .update({ deleted_at: restore ? null : new Date().toISOString() })
        .eq('id', storeId)
        .select()
        .single();
      if (error) throw error;
      await logAction(service, req, user.id, restore ? 'restore' : 'delete', 'store', storeId, null, data, storeId);
      return data;
    }
    case 'members.list': {
      const storeId = String(payload.store_id ?? '');
      const { data, error } = await service.from('store_members').select('*').eq('store_id', storeId);
      if (error) throw error;
      return data ?? [];
    }
    case 'members.add':
    case 'members.update': {
      const storeId = String(payload.store_id ?? '');
      const userId = String(payload.user_id ?? '');
      const role = ALLOWED_ROLES.includes(payload.role) ? payload.role : 'seller';
      if (!storeId || !userId) throw new Error('store_id e user_id são obrigatórios');
      const { data, error } = action === 'members.add'
        ? await service.from('store_members').upsert({ store_id: storeId, user_id: userId, role }, { onConflict: 'store_id,user_id' }).select().single()
        : await service.from('store_members').update({ role }).eq('store_id', storeId).eq('user_id', userId).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, action === 'members.add' ? 'create' : 'update', 'store_member', `${storeId}:${userId}`, null, data, storeId);
      return data;
    }
    case 'members.remove': {
      const storeId = String(payload.store_id ?? '');
      const userId = String(payload.user_id ?? '');
      const { error } = await service.from('store_members').delete().eq('store_id', storeId).eq('user_id', userId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'store_member', `${storeId}:${userId}`, null, null, storeId);
      return { ok: true };
    }
    case 'plans.list':
      return listPlans(service);
    case 'plans.create': {
      const slug = slugify(String(payload.slug ?? payload.name ?? 'plano'));
      const compareAtRaw = payload.compare_at_price_cents;
      const { data, error } = await service.from('plans').insert({
        slug,
        name: String(payload.name ?? 'Novo plano'),
        price_cents: Number(payload.price_cents ?? 0),
        compare_at_price_cents:
          compareAtRaw === undefined || compareAtRaw === null || compareAtRaw === ''
            ? null
            : Number(compareAtRaw),
        cycle_months: Number(payload.cycle_months ?? 1),
        limits: payload.limits ?? {},
        description: String(payload.description ?? ''),
        checkout_url: payload.checkout_url ?? null,
        checkout_provider: payload.checkout_provider ?? 'kiwify',
        kiwify_offer_id: payload.kiwify_offer_id ?? null,
        popular: Boolean(payload.popular ?? false),
        active: payload.active !== false,
        sort_order: Number(payload.sort_order ?? 0),
      }).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'create', 'plan', data.id, null, data);
      return data;
    }
    case 'plans.update': {
      const planId = String(payload.plan_id ?? '');
      if (!planId) throw new Error('plan_id é obrigatório');
      const allowed = ['name', 'slug', 'price_cents', 'compare_at_price_cents', 'cycle_months', 'limits', 'description', 'checkout_url', 'checkout_provider', 'kiwify_offer_id', 'popular', 'active', 'sort_order'];
      const update: Record<string, any> = {};
      for (const key of allowed) if (payload[key] !== undefined) update[key] = payload[key];
      if (update.slug) update.slug = slugify(String(update.slug));
      const { data: before } = await service.from('plans').select('*').eq('id', planId).maybeSingle();
      const { data, error } = await service.from('plans').update(update).eq('id', planId).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'plan', planId, before, data);
      return data;
    }
    case 'plans.delete': {
      const planId = String(payload.plan_id ?? '');
      if (!planId) throw new Error('plan_id é obrigatório');
      const { count } = await service
        .from('subscriptions')
        .select('*', { count: 'exact', head: true })
        .eq('plan_id', planId)
        .in('status', ['active', 'trialing', 'past_due']);
      if ((count ?? 0) > 0) {
        const { data } = await service.from('plans').update({ active: false }).eq('id', planId).select().single();
        await logAction(service, req, user.id, 'deactivate', 'plan', planId, null, data);
        return { ok: true, deactivated: true };
      }
      const { data: before } = await service.from('plans').select('*').eq('id', planId).maybeSingle();
      const { error } = await service.from('plans').delete().eq('id', planId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'plan', planId, before, null);
      return { ok: true, deactivated: false };
    }
    case 'subscriptions.list':
      return listSubscriptions(service, payload);
    case 'subscriptions.create': {
      const storeId = String(payload.store_id ?? '');
      const planId = String(payload.plan_id ?? '');
      if (!storeId || !planId) throw new Error('store_id e plan_id são obrigatórios');
      const { data: plan } = await service.from('plans').select('*').eq('id', planId).single();
      const periodEnd = payload.current_period_end
        ? new Date(payload.current_period_end).toISOString()
        : new Date(Date.now() + (plan?.cycle_months ?? 1) * 30 * 86400000).toISOString();
      const { data, error } = await service.from('subscriptions').insert({
        store_id: storeId,
        plan_id: planId,
        status: payload.status ?? 'active',
        current_period_end: periodEnd,
        trial_ends_at: payload.trial_ends_at ?? null,
        provider: 'manual',
      }).select().single();
      if (error) throw error;
      await service.from('stores').update({ plan_slug: plan.slug, plan_name: plan.name }).eq('id', storeId);
      await logAction(service, req, user.id, 'create', 'subscription', data.id, null, data, storeId);
      return data;
    }
    case 'subscriptions.update': {
      const subscriptionId = String(payload.subscription_id ?? '');
      if (!subscriptionId) throw new Error('subscription_id é obrigatório');
      const allowed = ['status', 'plan_id', 'current_period_end', 'trial_ends_at', 'canceled_at'];
      const update: Record<string, any> = {};
      for (const key of allowed) if (payload[key] !== undefined) update[key] = payload[key];
      const { data: before } = await service.from('subscriptions').select('*').eq('id', subscriptionId).maybeSingle();
      const { data, error } = await service.from('subscriptions').update(update).eq('id', subscriptionId).select().single();
      if (error) throw error;
      if (data.plan_id) {
        const { data: plan } = await service.from('plans').select('slug,name').eq('id', data.plan_id).maybeSingle();
        if (plan) await service.from('stores').update({ plan_slug: plan.slug, plan_name: plan.name }).eq('id', data.store_id);
      }
      await logAction(service, req, user.id, 'update', 'subscription', subscriptionId, before, data, data.store_id);
      return data;
    }
    case 'payments.list':
      return listPayments(service, payload);
    case 'payments.create_manual': {
      const storeId = String(payload.store_id ?? '');
      const amount = Number(payload.amount_cents ?? 0);
      if (!storeId || amount <= 0) throw new Error('store_id e amount_cents são obrigatórios');
      const { data, error } = await service.from('payments').insert({
        store_id: storeId,
        subscription_id: payload.subscription_id ?? null,
        provider: 'manual',
        provider_order_id: `manual-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
        status: payload.status ?? 'paid',
        amount_cents: amount,
        paid_at: new Date().toISOString(),
        raw_payload: { source: 'admin-manual', note: payload.note ?? '' },
      }).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'create', 'payment', data.id, null, data, storeId);
      return data;
    }
    case 'payments.refund': {
      const paymentId = String(payload.payment_id ?? '');
      if (!paymentId) throw new Error('payment_id e obrigatorio');
      const { data: before } = await service.from('payments').select('*').eq('id', paymentId).maybeSingle();
      if (!before) throw new Error('pagamento nao encontrado');

      if (before.provider === 'mercadopago') {
        await refundMercadoPagoPayment(String(before.provider_order_id));
        const { data: subscription } = await service
          .from('subscriptions')
          .select('id')
          .eq('provider', 'mercadopago')
          .eq('provider_subscription_id', String(before.provider_order_id))
          .in('status', ['active', 'trialing', 'past_due'])
          .maybeSingle();
        if (subscription?.id) {
          await service
            .from('subscriptions')
            .update({ status: 'canceled', canceled_at: new Date().toISOString() })
            .eq('id', subscription.id);
        }
      }

      const { data, error } = await service
        .from('payments')
        .update({
          status: 'refunded',
          updated_at: new Date().toISOString(),
        })
        .eq('id', paymentId)
        .select()
        .single();
      if (error) throw error;
      await logAction(service, req, user.id, 'refund', 'payment', paymentId, before, data, data.store_id ?? null);
      return data;
    }
    case 'usage.list':
      return listUsage(service, payload);
    case 'usage.adjust': {
      const storeId = String(payload.store_id ?? '');
      const feature = String(payload.feature ?? '');
      const period = String(payload.period_start ?? new Date().toISOString().slice(0, 10));
      if (!storeId || !feature) throw new Error('store_id e feature são obrigatórios');
      const { data, error } = await service.from('usage_counters').upsert({
        store_id: storeId,
        feature,
        period_start: period,
        used: Math.max(Number(payload.used ?? 0), 0),
        limit_value: Math.max(Number(payload.limit_value ?? 0), 0),
        updated_at: new Date().toISOString(),
      }, { onConflict: 'store_id,feature,period_start' }).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'usage_counter', data.id, null, data, storeId);
      return data;
    }
    case 'usage.reset': {
      const storeId = String(payload.store_id ?? '');
      const feature = String(payload.feature ?? '');
      if (!storeId || !feature) throw new Error('store_id e feature são obrigatórios');
      const { error } = await service
        .from('usage_counters')
        .update({ used: 0 })
        .eq('store_id', storeId)
        .eq('feature', feature);
      if (error) throw error;
      await logAction(service, req, user.id, 'reset', 'usage_counter', `${storeId}:${feature}`, null, null, storeId);
      return { ok: true };
    }
    case 'audit.list':
      return listAudit(service, payload);
    case 'settings.list': {
      const { data, error } = await service.from('app_settings').select('*').order('key');
      if (error) throw error;
      return data ?? [];
    }
    case 'settings.upsert': {
      const key = String(payload.key ?? '').trim();
      if (!key) throw new Error('key é obrigatório');
      const { data, error } = await service.from('app_settings').upsert({
        key,
        value: payload.value ?? {},
        updated_at: new Date().toISOString(),
      }, { onConflict: 'key' }).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'app_setting', key, null, data);
      return data;
    }
    case 'settings.delete': {
      const key = String(payload.key ?? '');
      if (!key) throw new Error('key é obrigatório');
      const { error } = await service.from('app_settings').delete().eq('key', key);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'app_setting', key, null, null);
      return { ok: true };
    }
    case 'webhooks.list': {
      const { data, error } = await service
        .from('webhook_events')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(300);
      if (error) throw error;
      return data ?? [];
    }
    case 'webhooks.delete': {
      const eventId = String(payload.event_id ?? '');
      if (!eventId) throw new Error('event_id é obrigatório');
      const { data: before } = await service.from('webhook_events').select('*').eq('id', eventId).maybeSingle();
      const { error } = await service.from('webhook_events').delete().eq('id', eventId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'webhook_event', eventId, before, null);
      return { ok: true };
    }
    case 'audit.delete': {
      const auditId = String(payload.audit_id ?? '');
      if (!auditId) throw new Error('audit_id é obrigatório');
      const { data: before } = await service.from('audit_logs').select('*').eq('id', auditId).maybeSingle();
      const { error } = await service.from('audit_logs').delete().eq('id', auditId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'audit_log', auditId, before, null);
      return { ok: true };
    }
    case 'integrations.set_secret': {
      const allowed = new Set([
        'GEMINI_API_KEY',
        'INFOSIMPLES_TOKEN',
        'TELEGRAM_BOT_TOKEN',
        'TELEGRAM_INTERNAL_SECRET',
        'RAPIDAPI_KEY',
        'OLX_RAPIDAPI_HOST',
        'FACEBOOK_RAPIDAPI_HOST',
        'APIFY_TOKEN',
        'OLX_ACTOR_ID',
        'FACEBOOK_ACTOR_ID',
        'SERPAPI_KEY',
        'KIWIFY_WEBHOOK_TOKEN',
        'KIWIFY_CLIENT_SECRET',
        'KIWIFY_ACCOUNT_ID',
        'MERCADOPAGO_ACCESS_TOKEN',
        'MERCADOPAGO_WEBHOOK_SECRET',
        'MERCADOPAGO_WEBHOOK_URL_TOKEN',
        'MERCADOPAGO_PUBLIC_KEY',
        'MERCADOPAGO_TEST_STORE_ID',
        'MERCADOPAGO_ENV',
        'MIXPANEL_TOKEN',
      ]);
      const name = String(payload.name ?? '');
      const value = String(payload.value ?? '');
      if (!allowed.has(name)) throw new Error('secret não permitido');
      if (!value) throw new Error('valor é obrigatório');
      const managementToken = Deno.env.get('ADMIN_MANAGEMENT_TOKEN');
      const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
      const projectRef = supabaseUrl.match(/https:\/\/([^.]+)\./)?.[1];
      if (!managementToken || !projectRef) {
        throw new Error('Gerenciamento de secrets não configurado no servidor.');
      }
      const response = await fetch(`https://api.supabase.com/v1/projects/${projectRef}/secrets`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${managementToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify([{ name, value }]),
      });
      if (!response.ok) {
        throw new Error(`Falha ao atualizar secret (${response.status}).`);
      }
      await logAction(service, req, user.id, 'update_secret', 'integration', name, null, { name });
      return { ok: true };
    }
    case 'radar.list': {
      const { data, error } = await service
        .from('radar_searches')
        .select('*')
        .is('deleted_at', null)
        .order('created_at', { ascending: false });
      if (error) throw error;
      const { data: stores } = await service.from('stores').select('id,name,slug');
      const storeMap = new Map((stores ?? []).map((item: any) => [item.id, item]));
      return (data ?? []).map((item: any) => ({ ...item, store: storeMap.get(item.store_id) ?? null }));
    }
    case 'radar.toggle': {
      const searchId = String(payload.search_id ?? '');
      const active = Boolean(payload.active);
      const { data, error } = await service.from('radar_searches').update({ active }).eq('id', searchId).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'radar_search', searchId, null, data, data.store_id);
      return data;
    }
    case 'radar.delete': {
      const searchId = String(payload.search_id ?? '');
      const { data, error } = await service
        .from('radar_searches')
        .update({ deleted_at: new Date().toISOString(), active: false })
        .eq('id', searchId)
        .select()
        .single();
      if (error) throw error;
      await service.from('opportunities').delete().eq('search_id', searchId);
      await service.from('search_runs').delete().eq('search_id', searchId);
      await logAction(service, req, user.id, 'delete', 'radar_search', searchId, null, data, data.store_id);
      return data;
    }
    case 'marketplace.list': {
      const { data, error } = await service
        .from('marketplace_listings')
        .select('*')
        .order('created_at', { ascending: false });
      if (error) throw error;
      const { data: stores } = await service.from('stores').select('id,name,slug');
      const storeMap = new Map((stores ?? []).map((item: any) => [item.id, item]));
      return (data ?? []).map((item: any) => ({ ...item, store: storeMap.get(item.store_id) ?? null }));
    }
    case 'marketplace.status': {
      const listingId = String(payload.listing_id ?? '');
      const status = String(payload.status ?? 'PAUSED').toUpperCase();
      const { data, error } = await service
        .from('marketplace_listings')
        .update({ status, updated_at: new Date().toISOString() })
        .eq('id', listingId)
        .select()
        .single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'marketplace_listing', listingId, null, data, data.store_id);
      return data;
    }
    case 'marketplace.delete': {
      const listingId = String(payload.listing_id ?? '');
      const { data: before } = await service.from('marketplace_listings').select('*').eq('id', listingId).maybeSingle();
      const { error } = await service.from('marketplace_listings').delete().eq('id', listingId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'marketplace_listing', listingId, before, null, before?.store_id ?? null);
      return { ok: true };
    }
    case 'suppliers.list': {
      const { data: suppliers, error } = await service
        .from('vip_suppliers')
        .select('*')
        .order('sort_order', { ascending: true })
        .order('name', { ascending: true });
      if (error) throw error;
      const { data: settings, error: settingsError } = await service
        .from('vip_supplier_settings')
        .select('*')
        .limit(1)
        .maybeSingle();
      if (settingsError) throw settingsError;
      return { suppliers: suppliers ?? [], settings: settings ?? null };
    }
    case 'suppliers.save': {
      const name = String(payload.name ?? '').trim();
      if (!name) throw new Error('name e obrigatorio');
      const row = {
        name,
        description: String(payload.description ?? ''),
        tags: String(payload.tags ?? ''),
        city: payload.city ?? null,
        state: payload.state ? String(payload.state).toUpperCase() : null,
        whatsapp: payload.whatsapp ?? null,
        link_url: payload.link_url ?? null,
        photo_url: payload.photo_url ?? null,
        sort_order: Number(payload.sort_order ?? 0),
        is_active: payload.is_active !== false,
      };
      const supplierId = String(payload.supplier_id ?? '').trim();
      if (supplierId) {
        const { data: before } = await service.from('vip_suppliers').select('*').eq('id', supplierId).maybeSingle();
        const { data, error } = await service
          .from('vip_suppliers')
          .update(row)
          .eq('id', supplierId)
          .select()
          .single();
        if (error) throw error;
        await logAction(service, req, user.id, 'update', 'vip_supplier', supplierId, before, data);
        return data;
      }
      const { data, error } = await service.from('vip_suppliers').insert(row).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'create', 'vip_supplier', data.id, null, data);
      return data;
    }
    case 'suppliers.delete': {
      const supplierId = String(payload.supplier_id ?? '');
      if (!supplierId) throw new Error('supplier_id e obrigatorio');
      const { data: before } = await service.from('vip_suppliers').select('*').eq('id', supplierId).maybeSingle();
      const { error } = await service.from('vip_suppliers').delete().eq('id', supplierId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'vip_supplier', supplierId, before, null);
      return { ok: true };
    }
    case 'suppliers.settings.save': {
      const row = {
        id: true,
        title: String(payload.title ?? '').trim() || 'Fornecedores VIP',
        subtitle: String(payload.subtitle ?? ''),
        group_title: String(payload.group_title ?? ''),
        group_description: String(payload.group_description ?? ''),
        group_url: payload.group_url ?? null,
        group_photo_url: payload.group_photo_url ?? null,
        price_cents: Math.max(Math.round(Number(payload.price_cents ?? 10700)), 0),
        disclaimer: String(payload.disclaimer ?? ''),
        updated_at: new Date().toISOString(),
      };
      const { data, error } = await service
        .from('vip_supplier_settings')
        .upsert(row, { onConflict: 'id' })
        .select()
        .single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'vip_supplier_settings', 'singleton', null, data);
      return data;
    }
    case 'referrals.list': {
      const { data, error } = await service
        .from('referrals')
        .select('*')
        .order('created_at', { ascending: false });
      if (error) throw error;
      const { data: stores } = await service.from('stores').select('id,name,slug');
      const storeMap = new Map((stores ?? []).map((item: any) => [item.id, item]));
      return (data ?? []).map((item: any) => ({
        ...item,
        store: storeMap.get(item.store_id) ?? null,
        referred_store: item.referred_store_id ? storeMap.get(item.referred_store_id) ?? null : null,
      }));
    }
    case 'referrals.create': {
      const code = String(payload.code ?? '').trim().toUpperCase();
      if (!code) throw new Error('code é obrigatório');
      const { data, error } = await service.from('referrals').insert({
        store_id: String(payload.store_id ?? ''),
        code,
        reward_cents: Number(payload.reward_cents ?? 0),
        status: String(payload.status ?? 'PENDING'),
        referred_store_id: payload.referred_store_id ?? null,
      }).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'create', 'referral', data.id, null, data, data.store_id);
      return data;
    }
    case 'referrals.update': {
      const referralId = String(payload.referral_id ?? '');
      const update: Record<string, any> = {};
      if (payload.status !== undefined) update.status = payload.status;
      if (payload.reward_cents !== undefined) update.reward_cents = Number(payload.reward_cents);
      const { data: before } = await service.from('referrals').select('*').eq('id', referralId).maybeSingle();
      const { data, error } = await service.from('referrals').update(update).eq('id', referralId).select().single();
      if (error) throw error;
      await logAction(service, req, user.id, 'update', 'referral', referralId, before, data, data.store_id);
      return data;
    }
    case 'referrals.delete': {
      const referralId = String(payload.referral_id ?? '');
      const { data: before } = await service.from('referrals').select('*').eq('id', referralId).maybeSingle();
      const { error } = await service.from('referrals').delete().eq('id', referralId);
      if (error) throw error;
      await logAction(service, req, user.id, 'delete', 'referral', referralId, before, null, before?.store_id ?? null);
      return { ok: true };
    }
    case 'notifications.broadcast': {
      const title = String(payload.title ?? '').trim();
      const body = String(payload.body ?? '').trim();
      if (!title || !body) throw new Error('title e body são obrigatórios');
      let query = service.from('stores').select('id').is('deleted_at', null);
      if (payload.store_id) query = query.eq('id', payload.store_id);
      if (payload.plan_slug) query = query.eq('plan_slug', payload.plan_slug);
      const { data: stores, error: storesError } = await query;
      if (storesError) throw storesError;
      const rows = (stores ?? []).map((store: any) => ({
        store_id: store.id,
        kind: 'SYSTEM',
        title,
        body,
        action_url: payload.action_url ?? null,
      }));
      if (rows.length === 0) return { sent: 0 };
      const { error } = await service.from('notifications').insert(rows);
      if (error) throw error;
      await logAction(service, req, user.id, 'broadcast', 'notification', null, null, { title, body, count: rows.length });
      return { sent: rows.length };
    }
    case 'notifications.history': {
      const { data, error } = await service
        .from('notifications')
        .select('*')
        .eq('kind', 'SYSTEM')
        .order('created_at', { ascending: false })
        .limit(100);
      if (error) throw error;
      return data ?? [];
    }
    case 'integrations.status':
      return integrationsStatus(service);
    default:
      throw new Error(`Unknown action: ${action}`);
  }
}

serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return errorResponse('Method not allowed', 405);

  try {
    const body = await req.json().catch(() => ({}));
    const action = String(body.action ?? '');
    const payload = (body.payload ?? {}) as Payload;
    if (!action) return errorResponse('action é obrigatório');

    const data = await handleAction(req, action, payload);
    return jsonResponse({ data });
  } catch (error) {
    console.error(error);
    const message = String(error instanceof Error ? error.message : error);
    if (message.includes('Unauthorized')) return errorResponse('Não autorizado', 401);
    if (message.includes('Forbidden')) return errorResponse('Acesso negado', 403);
    return errorResponse(message, 400);
  }
});
