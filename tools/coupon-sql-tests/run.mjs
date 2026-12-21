import {
  createDatabase,
  asUser,
  asAnon,
  asService,
  resetRole,
  expectError,
  assert,
  assertEqual,
} from './harness.mjs';

const IDS = {
  couponAdmin: '00000000-0000-4000-8000-000000000101',
  platformAdmin: '00000000-0000-4000-8000-000000000102',
  user1: '00000000-0000-4000-8000-000000000111',
  user2: '00000000-0000-4000-8000-000000000112',
  user3: '00000000-0000-4000-8000-000000000113',
  user4: '00000000-0000-4000-8000-000000000114',
  user5: '00000000-0000-4000-8000-000000000115',
  emailA: '00000000-0000-4000-8000-000000000116',
  emailB: '00000000-0000-4000-8000-000000000117',
  unconfirmed: '00000000-0000-4000-8000-000000000118',
};

const results = [];
let groupName = '';

function group(name) {
  groupName = name;
  console.log(`\n${name}`);
}

async function test(name, fn) {
  try {
    await fn();
    results.push({ group: groupName, name, ok: true });
    console.log(`  ok  ${name}`);
  } catch (error) {
    results.push({ group: groupName, name, ok: false, error: error?.message ?? String(error) });
    console.log(`FAIL  ${name}\n      ${error?.message ?? error}`);
  }
}

const { db, applied } = await createDatabase();
console.log(`Migrations applied: ${applied.length}`);
assert(applied.some((name) => name.includes('20261220030000_coupons_access.sql')), 'coupon migration applied');

async function rows(sql, params) {
  return (await db.query(sql, params)).rows;
}

async function one(sql, params) {
  return (await rows(sql, params))[0];
}

async function q(sql, params) {
  return (await db.query(sql, params)).rows;
}

async function seedUsers() {
  await asService(db);
  const meta = (data) => JSON.stringify(data);
  await q(
    `insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data) values
      ($1, 'coupon-admin@teste.com', now(), $2),
      ($3, 'platform-admin@teste.com', now(), $4),
      ($5, 'u1@teste.com', now(), $6),
      ($7, 'u2@teste.com', now(), $8),
      ($9, 'u3@teste.com', now(), $10),
      ($11, 'u4@teste.com', now(), $12),
      ($13, 'u5@teste.com', now(), $14),
      ($15, 'dup@teste.com', now(), $16),
      ($17, 'DUP@teste.com', now(), $18),
      ($19, 'unconfirmed@teste.com', null, $20)`,
    [
      IDS.couponAdmin, meta({ name: 'Coupon Admin' }),
      IDS.platformAdmin, meta({ name: 'Platform Admin' }),
      IDS.user1, meta({ name: 'User 1', full_name: 'User 1', store_name: 'Loja Um', coupon_code: 'halmex3dias' }),
      IDS.user2, meta({ name: 'User 2', store_name: 'Loja Dois' }),
      IDS.user3, meta({ name: 'User 3', store_name: 'Loja Três' }),
      IDS.user4, meta({ name: 'User 4', store_name: 'Loja Quatro' }),
      IDS.user5, meta({ name: 'User 5', store_name: 'Loja Cinco' }),
      IDS.emailA, meta({ name: 'Email A', store_name: 'Loja A' }),
      IDS.emailB, meta({ name: 'Email B', store_name: 'Loja B' }),
      IDS.unconfirmed, meta({ name: 'Sem Confirmar', store_name: 'Loja Sem Confirmar' }),
    ],
  );
  await q(`update public.profiles set is_platform_admin = true where user_id = $1`, [IDS.platformAdmin]);
  await q(`insert into public.coupon_admins (user_id, note) values ($1, 'teste')`, [IDS.couponAdmin]);
}

await seedUsers();

async function createCoupon({
  name = 'Campanha Teste',
  code = null,
  days = 3,
  from = new Date(Date.now() - 60 * 1000).toISOString(),
  until = new Date(Date.now() + 30 * 86400000).toISOString(),
  max = 100,
  description = 'Teste',
} = {}) {
  await asUser(db, IDS.couponAdmin);
  const res = await one(
    `select public.coupon_admin_create($1, $2, $3::timestamptz, $4::timestamptz, $5, $6, $7) as result`,
    [name, days, from, until, max, code, description],
  );
  return res.result;
}

function approxDate(iso, expectedMs, toleranceMs = 60 * 1000) {
  const actual = new Date(iso).getTime();
  const diff = Math.abs(actual - expectedMs);
  assert(diff <= toleranceMs, `expected date near ${new Date(expectedMs).toISOString()}, got ${iso} (diff ${diff}ms)`);
}

// ---------------------------------------------------------------------------
group('Autorização e RLS');
// ---------------------------------------------------------------------------

let couponA;

await test('admin autorizado cria cupom e normaliza o código', async () => {
  couponA = await createCoupon({ name: 'Campanha 3 dias', code: 'halmex3dias', days: 3, max: 100 });
  assertEqual(couponA.code, 'HALMEX3DIAS', 'código normalizado');
  assertEqual(couponA.status, 'active', 'status inicial');
  assertEqual(couponA.duration_days, 3, 'duração');
  assertEqual(couponA.redemptions_count, 0, 'sem resgates');
});

await test('admite código personalizado e gera código automático', async () => {
  const custom = await createCoupon({ name: 'Custom', code: 'meu-cupom_1', days: 5, max: 5 });
  assertEqual(custom.code, 'MEU-CUPOM_1', 'código personalizado normalizado');

  await asUser(db, IDS.couponAdmin);
  const generated = await one(`select public.coupon_admin_generate_code('PROMO') as code`);
  assert(/^PROMO[A-Z0-9]{6}$/.test(generated.code), `código gerado inválido: ${generated.code}`);

  const auto = await createCoupon({ name: 'Automático', code: null, days: 2, max: 3 });
  assert(/^HALMEX[A-Z0-9]{6,10}$/.test(auto.code), `código automático inválido: ${auto.code}`);
});

await test('usuário comum não acessa gerenciador nem RPCs administrativas', async () => {
  await asUser(db, IDS.user1);
  await expectError(
    db,
    `select public.coupon_admin_create('X', 3, now(), now() + interval '1 day', 1, 'XXXX', '')`,
    [],
    /forbidden/,
  );
  await expectError(db, `select public.coupon_admin_list()`, [], /forbidden/);
  await expectError(db, `select public.coupon_admin_stats()`, [], /forbidden/);
  await expectError(db, `select public.coupon_admin_redemptions()`, [], /forbidden/);
  const listed = await q(`select id from public.coupons`);
  assertEqual(listed.length, 0, 'RLS não expõe cupons a usuário comum');
  const adminFlag = await one(`select public.coupon_is_admin() as ok`);
  assertEqual(adminFlag.ok, false, 'coupon_is_admin false');
});

await test('platform admin sem autorização específica não herda permissão de cupons', async () => {
  await asUser(db, IDS.platformAdmin);
  await expectError(db, `select public.coupon_admin_list()`, [], /forbidden/);
  const listed = await q(`select id from public.coupons`);
  assertEqual(listed.length, 0, 'RLS também bloqueia platform admin não autorizado');
  const adminFlag = await one(`select public.coupon_is_admin() as ok`);
  assertEqual(adminFlag.ok, false, 'is_coupon_admin false para platform admin comum');
});

await test('admin autorizado lê cupons via RLS e não consegue escrever direto na tabela', async () => {
  await asUser(db, IDS.couponAdmin);
  const flag = await one(`select public.coupon_is_admin() as ok`);
  assertEqual(flag.ok, true, 'coupon_is_admin true');
  const listed = await q(`select id, code from public.coupons`);
  assert(listed.length >= 3, 'RLS libera leitura para admin de cupons');
  await expectError(
    db,
    `insert into public.coupons (campaign_name, code, duration_days, valid_from, valid_until, max_redemptions) values ('Hack', 'HACK', 3, now(), now() + interval '1 day', 1)`,
    [],
    /permission denied|row-level security/i,
  );
});

// ---------------------------------------------------------------------------
group('Pré-validação pública');
// ---------------------------------------------------------------------------

async function setClientIp(ip) {
  await db.query(`select set_config('request.headers', $1, false)`, [
    JSON.stringify({ 'x-forwarded-for': ip }),
  ]);
}

await test('precheck valida cupom ativo normalizando código sem expor e-mail', async () => {
  await asAnon(db);
  await setClientIp('198.51.100.1');
  const res = await one(`select public.coupon_precheck(' halmex3dias ', 'U1@TESTE.COM') as result`);
  assertEqual(res.result.valid, true, 'válido');
  assertEqual(res.result.code, 'HALMEX3DIAS', 'código normalizado');
  assertEqual(res.result.duration_days, 3, 'duração');
  assert(!Object.prototype.hasOwnProperty.call(res.result, 'email_available'), 'não revela disponibilidade de e-mail');

  await setClientIp('198.51.100.2');
  const other = await one(`select public.coupon_precheck('halmex3dias', 'novo@teste.com') as result`);
  assertEqual(other.result.valid, true, 'mesmo resultado para e-mail novo');
  assert(!Object.prototype.hasOwnProperty.call(other.result, 'email_available'), 'resposta pública igual para qualquer e-mail');
});

await test('precheck retorna motivos para inexistente e código inválido', async () => {
  await asAnon(db);
  await setClientIp('198.51.100.3');
  const missing = await one(`select public.coupon_precheck('NAOEXISTE', 'novo@teste.com') as result`);
  assertEqual(missing.result.valid, false, 'inexistente');
  assertEqual(missing.result.reason, 'not_found', 'motivo');

  const invalid = await one(`select public.coupon_precheck('!!', 'novo@teste.com') as result`);
  assertEqual(invalid.result.reason, 'invalid_code', 'código inválido');
});

await test('precheck limita tentativas por IP', async () => {
  await asAnon(db);
  await setClientIp('198.51.100.4');
  let last;
  for (let i = 0; i < 32; i += 1) {
    last = await one(`select public.coupon_precheck('HALMEX3DIAS', 'limite@teste.com') as result`);
  }
  assertEqual(last.result.valid, false, 'bloqueado');
  assertEqual(last.result.reason, 'rate_limited', 'motivo');
});

// ---------------------------------------------------------------------------
group('Resgate atômico e regras');
// ---------------------------------------------------------------------------

await test('usuário sem e-mail confirmado não resgata', async () => {
  await asUser(db, IDS.unconfirmed);
  await expectError(db, `select public.redeem_coupon('HALMEX3DIAS') as result`, [], /email_not_confirmed/);
  await asService(db);
  const count = await one(`select count(*)::int as c from public.coupon_redemptions`);
  assertEqual(count.c, 0, 'nenhum resgate consumido');
});

await test('cadastro com cupom cria loja, assinatura central e resgate', async () => {
  await asUser(db, IDS.user1);
  const res = await one(`select public.redeem_coupon(null) as result`);
  assertEqual(res.result.ok, true, 'ok');
  assertEqual(res.result.coupon_code, 'HALMEX3DIAS', 'código do metadata normalizado');
  assertEqual(res.result.duration_days, 3, 'duração vem do servidor');
  assertEqual(res.result.redemptions_count, 1, 'contador incrementado');

  const store = await one(`select * from public.stores where id = $1`, [res.result.store_id]);
  assertEqual(store.name, 'Loja Um', 'nome da loja do metadata');
  assertEqual(store.plan_slug, 'coupon', 'plano da loja');
  assertEqual(store.owner_id, IDS.user1, 'dono');

  const member = await one(`select role from public.store_members where store_id = $1 and user_id = $2`, [store.id, IDS.user1]);
  assertEqual(member.role, 'owner', 'membro owner');

  const sub = await one(`select * from public.subscriptions where id = $1`, [res.result.subscription_id]);
  assertEqual(sub.status, 'active', 'assinatura ativa');
  assertEqual(sub.provider, 'coupon', 'provider coupon');
  assert(sub.provider_subscription_id.startsWith('coupon:'), 'provider_subscription_id identificado');
  approxDate(sub.current_period_end, Date.now() + 3 * 86400000, 2 * 60 * 1000);

  const redemption = await one(`select * from public.coupon_redemptions where id = $1`, [res.result.redemption_id]);
  assertEqual(redemption.email_normalized, 'u1@teste.com', 'e-mail normalizado');
  assertEqual(redemption.coupon_code, 'HALMEX3DIAS', 'código no histórico');
  assertEqual(redemption.duration_days, 3, 'duração no histórico');
  assertEqual(redemption.status, 'active', 'status do resgate');
});

await test('mesmo usuário não reutiliza o mesmo cupom', async () => {
  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('HALMEX3DIAS') as result`, [], /coupon_already_used_by_user|active_access_exists/);
  // Força o caso de assinatura expirada para validar a unicidade usuário+cupom.
  await asService(db);
  await q(`update public.subscriptions set status = 'expired', current_period_end = now() - interval '1 day' where store_id = (select store_id from public.coupon_redemptions where user_id = $1 limit 1)`, [IDS.user1]);
  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('HALMEX3DIAS') as result`, [], /coupon_already_used_by_user/);
  await asService(db);
  const count = await one(`select redemptions_count from public.coupons where code = 'HALMEX3DIAS'`);
  assertEqual(count.redemptions_count, 1, 'contador não subiu');
});

await test('mesmo e-mail normalizado não reutiliza o mesmo cupom em outra conta', async () => {
  await createCoupon({ name: 'Email único', code: 'EMAILUNICO', days: 2, max: 5 });

  await asUser(db, IDS.emailA);
  const ok = await one(`select public.redeem_coupon('EMAILUNICO') as result`);
  assertEqual(ok.result.ok, true, 'primeiro e-mail resgata');

  await asUser(db, IDS.emailB);
  await expectError(db, `select public.redeem_coupon('EMAILUNICO') as result`, [], /coupon_already_used_by_email/);
});

await test('limite global de resgates é respeitado e não ultrapassa', async () => {
  await createCoupon({ name: 'Limite 2', code: 'LIMITE2', days: 1, max: 2 });
  await asUser(db, IDS.user3);
  await one(`select public.redeem_coupon('LIMITE2') as result`);
  await asUser(db, IDS.user4);
  await one(`select public.redeem_coupon('LIMITE2') as result`);
  await asUser(db, IDS.user5);
  await expectError(db, `select public.redeem_coupon('LIMITE2') as result`, [], /coupon_limit_reached/);

  await asAnon(db);
  await setClientIp('198.51.100.5');
  const pre = await one(`select public.coupon_precheck('LIMITE2', 'novo@teste.com') as result`);
  assertEqual(pre.result.valid, false, 'precheck bloqueia limite atingido');
  assertEqual(pre.result.reason, 'limit_reached', 'motivo limite');

  await asService(db);
  const row = await one(`select redemptions_count, max_redemptions from public.coupons where code = 'LIMITE2'`);
  assertEqual(row.redemptions_count, 2, 'contador igual ao máximo');
});

await test('cupom pausado, cancelado, expirado e fora da janela não são resgatados', async () => {
  const paused = await createCoupon({ name: 'Pausado', code: 'PAUSADO', days: 2, max: 5 });
  await asUser(db, IDS.couponAdmin);
  await one(`select public.coupon_admin_set_status($1, 'paused') as result`, [paused.id]);

  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('PAUSADO') as result`, [], /coupon_paused/);

  const canceled = await createCoupon({ name: 'Cancelado', code: 'CANCELADO', days: 2, max: 5 });
  await asUser(db, IDS.couponAdmin);
  await one(`select public.coupon_admin_set_status($1, 'canceled') as result`, [canceled.id]);
  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('CANCELADO') as result`, [], /coupon_canceled/);

  const expired = await createCoupon({ name: 'Expirado', code: 'EXPIRADO', days: 2, max: 5 });
  await asService(db);
  await q(
    `update public.coupons set valid_from = now() - interval '10 days', valid_until = now() - interval '1 day' where id = $1`,
    [expired.id],
  );
  await asAnon(db);
  await setClientIp('198.51.100.6');
  const preExpired = await one(`select public.coupon_precheck('EXPIRADO', 'novo@teste.com') as result`);
  assertEqual(preExpired.result.reason, 'expired', 'precheck expirado');
  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('EXPIRADO') as result`, [], /coupon_expired/);

  const future = await createCoupon({
    name: 'Futuro',
    code: 'FUTURO',
    days: 2,
    max: 5,
    from: new Date(Date.now() + 2 * 86400000).toISOString(),
    until: new Date(Date.now() + 10 * 86400000).toISOString(),
  });
  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('FUTURO') as result`, [], /coupon_not_started/);
  await asAnon(db);
  await setClientIp('198.51.100.7');
  const preFuture = await one(`select public.coupon_precheck('FUTURO', 'novo@teste.com') as result`);
  assertEqual(preFuture.result.reason, 'not_started', 'precheck não iniciado');
});

await test('cupom inexistente falha com código claro', async () => {
  await asUser(db, IDS.user1);
  await expectError(db, `select public.redeem_coupon('NAOEXISTE') as result`, [], /coupon_not_found/);
});

// ---------------------------------------------------------------------------
group('Expiração, renovação e assinatura paga');
// ---------------------------------------------------------------------------

await test('expiração automática bloqueia quota e mantém histórico', async () => {
  // user2 resgata o cupom principal e depois expira.
  await asUser(db, IDS.user2);
  const first = await one(`select public.redeem_coupon('HALMEX3DIAS') as result`);
  const storeId = first.result.store_id;

  await asService(db);
  await q(
    `update public.coupon_redemptions set access_started_at = now() - interval '5 days', access_expires_at = now() - interval '1 day' where id = $1`,
    [first.result.redemption_id],
  );
  await q(
    `update public.subscriptions set current_period_end = now() - interval '1 day' where id = $1`,
    [first.result.subscription_id],
  );
  await one(`select public.expire_subscriptions() as n`);
  await one(`select public.expire_coupons() as n`);

  const sub = await one(`select status from public.subscriptions where id = $1`, [first.result.subscription_id]);
  assertEqual(sub.status, 'expired', 'assinatura promocional expirada');
  const redemption = await one(`select status from public.coupon_redemptions where id = $1`, [first.result.redemption_id]);
  assertEqual(redemption.status, 'expired', 'resgate expirado');

  await asUser(db, IDS.user2);
  await expectError(
    db,
    `select public.consume_quota($1::uuid, 'searches', 1) as result`,
    [storeId],
    /subscription required|feature not available/,
  );
  const usage = await q(`select * from public.my_usage($1::uuid)`, [storeId]);
  assertEqual(usage[0].limit_value, 0, 'sem limite de busca após expirar');
});

await test('usuário bloqueado pode renovar com outro cupom sem apagar histórico', async () => {
  await createCoupon({ name: 'Renovação', code: 'RENOVAR', days: 7, max: 5 });
  await asUser(db, IDS.user2);
  const first = await one(`select store_id from public.coupon_redemptions where user_id = $1 order by redeemed_at asc limit 1`, [IDS.user2]);
  const renewal = await one(`select public.redeem_coupon('RENOVAR') as result`);
  assertEqual(renewal.result.ok, true, 'renovação ok');
  assertEqual(renewal.result.store_id, first.store_id, 'reutiliza a mesma loja');
  assertEqual(renewal.result.duration_days, 7, 'nova duração');

  await asService(db);
  const list = await q(`select * from public.coupon_redemptions where user_id = $1 order by redeemed_at asc`, [IDS.user2]);
  assertEqual(list.length, 2, 'histórico preservado com dois resgates');
  assertEqual(list[0].coupon_code, 'HALMEX3DIAS', 'resgate antigo mantido');
  assertEqual(list[1].coupon_code, 'RENOVAR', 'novo resgate registrado');
});

await test('assinatura paga prevalece sobre cupom expirado', async () => {
  // user1 converte para plano pago antes de o cupom expirar.
  await asService(db);
  const redemption = await one(`select * from public.coupon_redemptions where user_id = $1 limit 1`, [IDS.user1]);
  await one(
    `select public.activate_subscription($1::uuid, 'mensal', 'infinitepay', $2, now() + interval '30 days', 'active') as r`,
    [redemption.store_id, 'paid-user1'],
  );
  await q(
    `update public.coupon_redemptions set access_started_at = now() - interval '5 days', access_expires_at = now() - interval '1 day' where id = $1`,
    [redemption.id],
  );
  await q(`update public.coupons set valid_until = now() - interval '1 minute' where code = 'HALMEX3DIAS'`);
  await one(`select public.expire_coupons() as n`);
  await one(`select public.expire_subscriptions() as n`);

  const active = await one(`select public.user_has_active_subscription($1::uuid) as ok`, [IDS.user1]);
  assertEqual(active.ok, true, 'assinatura paga continua ativa');
  const paid = await one(
    `select status, provider from public.subscriptions where store_id = $1 and provider = 'infinitepay' order by created_at desc limit 1`,
    [redemption.store_id],
  );
  assertEqual(paid.status, 'active', 'status pago ativo');
  assertEqual(paid.provider, 'infinitepay', 'provider pago');

  await asUser(db, IDS.user1);
  const quota = await one(`select public.consume_quota($1::uuid, 'searches', 1) as result`, [redemption.store_id]);
  assertEqual(quota.result.limit, 5, 'quota do plano mensal liberada');
});

// ---------------------------------------------------------------------------
group('Painel, filtros e conversão');
// ---------------------------------------------------------------------------

await test('estatísticas, listas e filtros do gerenciador', async () => {
  await asUser(db, IDS.couponAdmin);
  const stats = await one(`select public.coupon_admin_stats() as result`);
  const s = stats.result;
  assert(s.total_coupons >= 8, 'total de cupons');
  assert(s.total_redemptions >= 5, 'total de resgates');
  assert(s.total_people >= 5, 'pessoas distintas');
  assert(s.paid_conversions >= 1, 'conversões pagas');
  assert(s.still_using >= 1, 'usuários ainda ativos');
  assert(s.expired_accesses >= 1, 'acessos expirados');
  assert(Array.isArray(s.campaigns) && s.campaigns.length >= 8, 'campanhas no stats');

  const unpaid = await one(`select public.coupon_admin_list('', 'unused', null) as result`);
  assert(Array.isArray(unpaid.result), 'lista não utilizados');
  assert(unpaid.result.every((c) => c.redemptions_count === 0), 'todos sem resgate');

  const search = await one(`select public.coupon_admin_list('limite 2', 'all', null) as result`);
  assertEqual(search.result.length, 1, 'busca por nome da campanha');
  assertEqual(search.result[0].code, 'LIMITE2', 'cupom encontrado');
  assertEqual(search.result[0].remaining_redemptions, 0, 'restantes');

  const redemptions = await one(`select public.coupon_admin_redemptions('', 'all', null) as result`);
  assert(redemptions.result.length >= 5, 'lista de resgates');
  const sample = redemptions.result.find((r) => r.coupon_code === 'RENOVAR');
  assert(sample, 'resgate de renovação listado');
  assertEqual(sample.store_name, 'Loja Dois', 'nome da loja');
  assertEqual(sample.email, 'u2@teste.com', 'e-mail');
  assertEqual(sample.status, 'active', 'status ativo');
  assert(sample.converted_to_paid === false, 'não convertido');

  const activeOnly = await one(`select public.coupon_admin_redemptions('', 'active', null) as result`);
  assert(activeOnly.result.every((r) => r.status === 'active'), 'filtro ativos');

  const paidOnly = await one(`select public.coupon_admin_redemptions('', 'paid', null) as result`);
  assert(paidOnly.result.some((r) => r.user_id === IDS.user1), 'filtro convertidos');
});

await test('admin pode editar cupom e desativar imediatamente', async () => {
  const created = await createCoupon({ name: 'Editável', code: 'EDITAVEL', days: 4, max: 10 });
  await asUser(db, IDS.couponAdmin);
  const updated = await one(
    `select public.coupon_admin_update($1, $2, null, $3, null, null, $4, $5, null) as result`,
    [created.id, 'Editada', 10, 20, 'Nova finalidade'],
  );
  assertEqual(updated.result.campaign_name, 'Editada', 'nome editado');
  assertEqual(updated.result.duration_days, 10, 'duração editada');
  assertEqual(updated.result.max_redemptions, 20, 'máximo editado');
  assertEqual(updated.result.description, 'Nova finalidade', 'descrição editada');

  await one(`select public.coupon_admin_set_status($1, 'paused') as result`, [created.id]);
  await asAnon(db);
  await setClientIp('198.51.100.8');
  const pre = await one(`select public.coupon_precheck('EDITAVEL', 'novo@teste.com') as result`);
  assertEqual(pre.result.reason, 'paused', 'pausado não valida');
});

await test('auditoria registra ações administrativas e resgates', async () => {
  await asService(db);
  const logs = await q(
    `select action, entity from public.audit_logs where action like 'coupon_%' order by created_at asc`,
  );
  assert(logs.some((l) => l.action === 'coupon_create' && l.entity === 'coupon'), 'log de criação');
  assert(logs.some((l) => l.action === 'coupon_update' && l.entity === 'coupon'), 'log de edição');
  assert(logs.some((l) => l.action === 'coupon_redeem' && l.entity === 'coupon_redemption'), 'log de resgate');
});

await test('dados de cupons não ficam expostos para anônimos', async () => {
  await asAnon(db);
  await expectError(db, `select * from public.coupons`, [], /permission denied/i);
  await expectError(db, `select * from public.coupon_redemptions`, [], /permission denied/i);
  await expectError(db, `select * from public.coupon_admins`, [], /permission denied/i);
});

// ---------------------------------------------------------------------------
group('RLS subscription-aware e API REST');
// ---------------------------------------------------------------------------

const R = {
  paid: '00000000-0000-4000-8000-000000000201',
  couponActive: '00000000-0000-4000-8000-000000000202',
  couponExpired: '00000000-0000-4000-8000-000000000203',
  canceled: '00000000-0000-4000-8000-000000000204',
  other: '00000000-0000-4000-8000-000000000205',
  trial: '00000000-0000-4000-8000-000000000206',
  trialNew: '00000000-0000-4000-8000-000000000207',
  storePaid: '00000000-0000-4000-8000-000000000301',
  storeCoupon: '00000000-0000-4000-8000-000000000302',
  storeExpired: '00000000-0000-4000-8000-000000000303',
  storeCanceled: '00000000-0000-4000-8000-000000000304',
  storeOther: '00000000-0000-4000-8000-000000000305',
  storeTrial: '00000000-0000-4000-8000-000000000306',
  prodPaid: '00000000-0000-4000-8000-000000000401',
  prodCoupon: '00000000-0000-4000-8000-000000000402',
  prodExpired: '00000000-0000-4000-8000-000000000403',
  prodCanceled: '00000000-0000-4000-8000-000000000404',
  prodOther: '00000000-0000-4000-8000-000000000405',
  prodTrial: '00000000-0000-4000-8000-000000000406',
  oppExpired: '00000000-0000-4000-8000-000000000501',
  fiadoExpired: '00000000-0000-4000-8000-000000000502',
  saleProduct: '00000000-0000-4000-8000-000000000503',
};

await asService(db);
await q(
  `insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data) values
    ($1, 'paid@teste.com', now(), '{"name":"Paid"}'),
    ($2, 'coupon-active@teste.com', now(), '{"name":"Coupon Active"}'),
    ($3, 'coupon-expired@teste.com', now(), '{"name":"Coupon Expired"}'),
    ($4, 'canceled@teste.com', now(), '{"name":"Canceled"}'),
    ($5, 'other@teste.com', now(), '{"name":"Other"}'),
    ($6, 'trial@teste.com', now(), '{"name":"Trial"}'),
    ($7, 'trial-new@teste.com', now(), '{"name":"Trial New"}')`,
  [R.paid, R.couponActive, R.couponExpired, R.canceled, R.other, R.trial, R.trialNew],
);
await q(
  `insert into public.stores (id, owner_id, name, slug, owner_name, plan_slug, plan_name) values
    ($1, $7, 'Loja Paga', 'loja-paga', 'Paid', 'mensal', 'Mensal'),
    ($2, $8, 'Loja Cupom Ativo', 'loja-cupom-ativo', 'Coupon Active', 'coupon', 'Acesso por Cupom'),
    ($3, $9, 'Loja Cupom Expirado', 'loja-cupom-expirado', 'Coupon Expired', 'coupon', 'Acesso por Cupom'),
    ($4, $10, 'Loja Cancelada', 'loja-cancelada', 'Canceled', 'mensal', 'Mensal'),
    ($5, $11, 'Loja Outra', 'loja-outra', 'Other', 'mensal', 'Mensal'),
    ($6, $12, 'Loja Trial', 'loja-trial', 'Trial', 'trial', 'Trial')`,
  [R.storePaid, R.storeCoupon, R.storeExpired, R.storeCanceled, R.storeOther, R.storeTrial, R.paid, R.couponActive, R.couponExpired, R.canceled, R.other, R.trial],
);
await q(
  `insert into public.store_members (store_id, user_id, role) values
    ($1, $7, 'owner'), ($2, $8, 'owner'), ($3, $9, 'owner'),
    ($4, $10, 'owner'), ($5, $11, 'owner'), ($6, $12, 'owner')`,
  [R.storePaid, R.storeCoupon, R.storeExpired, R.storeCanceled, R.storeOther, R.storeTrial, R.paid, R.couponActive, R.couponExpired, R.canceled, R.other, R.trial],
);
await q(
  `insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
   select $1, p.id, 'active', now() - interval '1 day', now() + interval '30 days', 'infinitepay' from public.plans p where p.slug = 'mensal'`,
  [R.storePaid],
);
await q(
  `insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
   select $1, p.id, 'active', now() - interval '1 day', now() + interval '10 days', 'coupon' from public.plans p where p.slug = 'coupon'`,
  [R.storeCoupon],
);
await q(
  `insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
   select $1, p.id, 'expired', now() - interval '10 days', now() - interval '1 day', 'coupon' from public.plans p where p.slug = 'coupon'`,
  [R.storeExpired],
);
await q(
  `insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
   select $1, p.id, 'canceled', now() - interval '10 days', now() + interval '20 days', 'infinitepay' from public.plans p where p.slug = 'mensal'`,
  [R.storeCanceled],
);
await q(
  `insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
   select $1, p.id, 'active', now() - interval '1 day', now() + interval '30 days', 'infinitepay' from public.plans p where p.slug = 'mensal'`,
  [R.storeOther],
);
await q(
  `insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, trial_ends_at, provider)
   select $1, p.id, 'trialing', now() - interval '1 day', now() + interval '2 days', now() + interval '2 days', 'trial' from public.plans p where p.slug = 'trial'`,
  [R.storeTrial],
);
await q(
  `insert into public.products (id, store_id, name, price_cents, cost_cents, stock_quantity, status) values
    ($1, $7, 'Produto Pago', 10000, 5000, 5, 'AVAILABLE'),
    ($2, $8, 'Produto Cupom Ativo', 10000, 5000, 5, 'AVAILABLE'),
    ($3, $9, 'Produto Cupom Expirado', 10000, 5000, 5, 'AVAILABLE'),
    ($4, $10, 'Produto Cancelado', 10000, 5000, 5, 'AVAILABLE'),
    ($5, $11, 'Produto Outra Loja', 10000, 5000, 5, 'AVAILABLE'),
    ($6, $12, 'Produto Trial', 10000, 5000, 5, 'AVAILABLE')`,
  [R.prodPaid, R.prodCoupon, R.prodExpired, R.prodCanceled, R.prodOther, R.prodTrial, R.storePaid, R.storeCoupon, R.storeExpired, R.storeCanceled, R.storeOther, R.storeTrial],
);
await q(
  `insert into public.opportunities (id, search_id, store_id, source, external_id, title, price_cents, average_price_cents)
   values ($1, null, $2, 'ENJOEI', 'ext-rls', 'Oportunidade Expirada', 10000, 12000)`,
  [R.oppExpired, R.storeExpired],
);
await q(
  `insert into public.fiados (id, store_id, customer_name, total_cents, paid_cents, status)
   values ($1, $2, 'Cliente Fiado', 10000, 0, 'OPEN')`,
  [R.fiadoExpired, R.storeExpired],
);
await q(
  `insert into public.products (id, store_id, name, price_cents, cost_cents, stock_quantity, status)
   values ($1, $2, 'Produto Venda Paga', 10000, 5000, 5, 'AVAILABLE')`,
  [R.saleProduct, R.storePaid],
);

await test('todas as políticas protegidas são subscription-aware', async () => {
  const tables = [
    'products', 'customers', 'fiados', 'fiado_installments', 'sales', 'sale_items',
    'service_orders', 'warranties', 'documents', 'financial_transactions',
    'inventory_movements', 'radar_searches', 'search_runs', 'opportunities',
    'ai_generations', 'ai_messages', 'ai_usage', 'imei_queries', 'notifications',
    'referrals', 'business_goals', 'store_photos', 'marketplace_listings',
  ];
  const inList = tables.map((t) => `'${t}'`).join(',');
  const policies = await q(
    `select tablename, policyname, coalesce(qual, '') || ' ' || coalesce(with_check, '') as expr
     from pg_policies where schemaname = 'public' and tablename in (${inList})`,
  );
  const missing = policies.filter((p) => {
    if (p.tablename === 'store_photos' && p.policyname === 'store_photos_public_read') return false;
    return !p.expr.includes('store_access_allowed') && !p.expr.includes('session_has_active_subscription');
  });
  assertEqual(missing.length, 0, `políticas sem assinatura: ${JSON.stringify(missing)}`);
});

await test('assinante pago e cupom ativo têm CRUD permitido em produtos', async () => {
  for (const [user, store, product, label] of [
    [R.paid, R.storePaid, R.prodPaid, 'pago'],
    [R.couponActive, R.storeCoupon, R.prodCoupon, 'cupom ativo'],
    [R.trial, R.storeTrial, R.prodTrial, 'trial'],
  ]) {
    await asUser(db, user);
    const listed = await q(`select id from public.products where store_id = $1`, [store]);
    assert(listed.length >= 1, `${label}: select permitido`);
    const inserted = await one(
      `insert into public.products (store_id, name, price_cents, cost_cents, stock_quantity, status)
       values ($1, $2, 1000, 500, 1, 'AVAILABLE') returning id`,
      [store, `Novo ${label}`],
    );
    assert(inserted.id, `${label}: insert permitido`);
    const updated = await one(`update public.products set name = $1 where id = $2 returning name`, [`Editado ${label}`, inserted.id]);
    assertEqual(updated.name, `Editado ${label}`, `${label}: update permitido`);
    await q(`delete from public.products where id = $1`, [inserted.id]);
    await asService(db);
    const after = await one(`select count(*)::int as c from public.products where id = $1`, [inserted.id]);
    assertEqual(after.c, 0, `${label}: delete permitido`);
  }
});

await test('cupom expirado e assinatura cancelada são bloqueados em SELECT/INSERT/UPDATE/DELETE', async () => {
  for (const [user, store, product, label] of [
    [R.couponExpired, R.storeExpired, R.prodExpired, 'cupom expirado'],
    [R.canceled, R.storeCanceled, R.prodCanceled, 'assinatura cancelada'],
  ]) {
    await asUser(db, user);
    const listed = await q(`select id from public.products where store_id = $1`, [store]);
    assertEqual(listed.length, 0, `${label}: select bloqueado`);
    await expectError(
      db,
      `insert into public.products (store_id, name, price_cents, cost_cents, stock_quantity, status)
       values ($1, 'Hack', 1000, 500, 1, 'AVAILABLE')`,
      [store],
      /row-level security|violates row-level security/i,
    );
    await q(`update public.products set name = 'Hack' where id = $1`, [product]);
    await q(`delete from public.products where id = $1`, [product]);
    await asService(db);
    const row = await one(`select name from public.products where id = $1`, [product]);
    assert(row && row.name !== 'Hack', `${label}: update bloqueado`);
    const count = await one(`select count(*)::int as c from public.products where id = $1`, [product]);
    assertEqual(count.c, 1, `${label}: delete bloqueado`);
  }
});

await test('usuário de outra loja e anônimo não acessam dados protegidos', async () => {
  await asUser(db, R.other);
  const listed = await q(`select id from public.products where store_id = $1`, [R.storePaid]);
  assertEqual(listed.length, 0, 'outra loja: select bloqueado');
  await expectError(
    db,
    `insert into public.products (store_id, name, price_cents, cost_cents, stock_quantity, status)
     values ($1, 'Hack', 1000, 500, 1, 'AVAILABLE')`,
    [R.storePaid],
    /row-level security/i,
  );
  await asAnon(db);
  await expectError(db, `select * from public.products limit 1`, [], /permission denied/i);
});

await test('administrador da plataforma preserva acesso mesmo sem assinatura', async () => {
  await asUser(db, IDS.platformAdmin);
  const listed = await q(`select id from public.products where store_id = $1`, [R.storeExpired]);
  assertEqual(listed.length, 1, 'admin lê loja expirada');
  await one(`update public.products set name = 'Admin Edit' where id = $1 returning id`, [R.prodExpired]);
});

await test('RPCs de negócio bloqueiam cupom expirado e liberam pagamento/cupom ativo', async () => {
  await asUser(db, R.couponExpired);
  await expectError(db, `select public.dashboard_stats($1::uuid, now() - interval '30 days', now())`, [R.storeExpired], /not allowed/);
  await expectError(db, `select public.get_business_goal($1::uuid, 2026, 12)`, [R.storeExpired], /not allowed/);
  await expectError(db, `select public.set_business_goal($1::uuid, 2026, 12, 1000)`, [R.storeExpired], /not allowed/);
  await expectError(
    db,
    `select public.create_sale($1::uuid, null, 'Cliente', null, 'CASH', 'pickup', 0, '', null, 1, '[{"product_id":"${R.prodExpired}","product_name":"X","quantity":1,"unit_price_cents":1000}]'::jsonb)`,
    [R.storeExpired],
    /not allowed/,
  );
  await expectError(
    db,
    `select public.register_fiado_payment($1::uuid, $2::uuid, 1000, now())`,
    [R.storeExpired, R.fiadoExpired],
    /not allowed/,
  );
  await expectError(
    db,
    `select public.import_opportunity_as_product($1::uuid, 1000, 2000)`,
    [R.oppExpired],
    /not allowed/,
  );
  await expectError(
    db,
    `select public.publish_marketplace_listing($1::uuid, 1000, '')`,
    [R.prodExpired],
    /not allowed/,
  );
  await expectError(db, `select * from public.marketplace_feed(10, 0)`, [], /subscription required/);
  await expectError(
    db,
    `select public.consume_quota($1::uuid, 'searches', 1)`,
    [R.storeExpired],
    /subscription required|feature not available/,
  );

  await asUser(db, R.paid);
  const dash = await one(`select public.dashboard_stats($1::uuid, now() - interval '30 days', now()) as result`, [R.storePaid]);
  assert(dash.result && typeof dash.result.revenue_cents === 'number', 'dashboard pago liberado');
  const sale = await one(
    `select public.create_sale($1::uuid, null, 'Cliente', null, 'CASH', 'pickup', 0, '', null, 1, $2::jsonb) as result`,
    [R.storePaid, JSON.stringify([{ product_id: R.saleProduct, product_name: 'Produto Venda Paga', quantity: 1, unit_price_cents: 10000 }])],
  );
  assert(sale.result && sale.result.id, 'create_sale pago liberado');
  const quota = await one(`select public.consume_quota($1::uuid, 'searches', 1) as result`, [R.storePaid]);
  assert(quota.result.limit > 0, 'consume_quota pago liberado');
  assertEqual((await one(`select public.store_has_active_subscription($1::uuid) as ok`, [R.storePaid])).ok, true, 'store_has_active_subscription pago');

  await asUser(db, R.couponActive);
  const dashCoupon = await one(`select public.dashboard_stats($1::uuid, now() - interval '30 days', now()) as result`, [R.storeCoupon]);
  assert(dashCoupon.result && typeof dashCoupon.result.revenue_cents === 'number', 'dashboard cupom ativo liberado');

  await asUser(db, IDS.platformAdmin);
  const dashAdmin = await one(`select public.dashboard_stats($1::uuid, now() - interval '30 days', now()) as result`, [R.storeExpired]);
  assert(dashAdmin.result && typeof dashAdmin.result.revenue_cents === 'number', 'dashboard admin liberado');
});

await test('ativação de trial exige e-mail confirmado e só ocorre uma vez', async () => {
  await asUser(db, IDS.unconfirmed);
  await expectError(db, `select public.activate_trial_account('Loja Sem Confirmar')`, [], /email_not_confirmed/);

  await setClientIp('203.0.113.10');
  await asUser(db, R.trialNew);
  const activated = await one(`select public.activate_trial_account('Loja Trial Nova') as result`);
  assertEqual(activated.result.ok, true, 'trial ativado');
  const store = await one(`select * from public.stores where id = $1`, [activated.result.store_id]);
  assertEqual(store.name, 'Loja Trial Nova', 'loja criada');
  assertEqual(store.plan_slug, 'trial', 'plano trial');
  const sub = await one(`select * from public.subscriptions where id = $1`, [activated.result.subscription_id]);
  assertEqual(sub.status, 'trialing', 'assinatura trialing');
  assertEqual(sub.provider, 'trial', 'provider trial');
  approxDate(sub.current_period_end, Date.now() + 3 * 86400000, 2 * 60 * 1000);
  const member = await one(`select role from public.store_members where store_id = $1 and user_id = $2`, [store.id, R.trialNew]);
  assertEqual(member.role, 'owner', 'membro owner');

  await expectError(db, `select public.activate_trial_account('Outra')`, [], /trial_already_used/);

  await asUser(db, R.paid);
  await expectError(db, `select public.activate_trial_account('Outra')`, [], /trial_already_used/);
});

await test('provision_paid_signup e ativação de assinatura paga seguem funcionando', async () => {
  await asService(db);
  const paidUser = '00000000-0000-4000-8000-000000000208';
  await q(
    `insert into auth.users (id, email, email_confirmed_at, raw_user_meta_data)
     values ($1, 'paid-new@teste.com', now(), '{"name":"Paid New"}')`,
    [paidUser],
  );
  const periodEnd = new Date(Date.now() + 30 * 86400000).toISOString();
  const provisioned = await one(
    `select public.provision_paid_signup($1::uuid, 'Loja Paga Nova', 'mensal', 'infinitepay', 'paid-regression-1', $2::timestamptz) as result`,
    [paidUser, periodEnd],
  );
  assertEqual(provisioned.result.plan_slug, 'mensal', 'plano pago provisionado');
  const active = await one(`select public.user_has_active_subscription($1::uuid) as ok`, [paidUser]);
  assertEqual(active.ok, true, 'assinatura paga ativa');
  await asUser(db, paidUser);
  const quota = await one(`select public.consume_quota($1::uuid, 'searches', 1) as result`, [provisioned.result.store_id]);
  assertEqual(quota.result.limit, 5, 'quota mensal');
  await asService(db);
  await one(
    `select public.activate_subscription($1::uuid, 'anual', 'infinitepay', 'paid-regression-2', now() + interval '365 days', 'active') as r`,
    [provisioned.result.store_id],
  );
  const activeRenewed = await one(`select public.user_has_active_subscription($1::uuid) as ok`, [paidUser]);
  assertEqual(activeRenewed.ok, true, 'renovação paga ativa');
});

await resetRole(db);

const failed = results.filter((r) => !r.ok);
console.log(`\n${results.length - failed.length}/${results.length} testes SQL passaram.`);
if (failed.length) {
  for (const item of failed) {
    console.error(`- [${item.group}] ${item.name}: ${item.error}`);
  }
  process.exit(1);
}
