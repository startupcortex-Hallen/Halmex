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

await test('precheck valida cupom ativo normalizando código e e-mail', async () => {
  await asAnon(db);
  const res = await one(`select public.coupon_precheck(' halmex3dias ', 'U1@TESTE.COM') as result`);
  assertEqual(res.result.valid, true, 'válido');
  assertEqual(res.result.code, 'HALMEX3DIAS', 'código normalizado');
  assertEqual(res.result.duration_days, 3, 'duração');
  assertEqual(res.result.email_available, false, 'e-mail existente detectado');
});

await test('precheck retorna motivos para inexistente, código inválido e e-mail disponível', async () => {
  await asAnon(db);
  const missing = await one(`select public.coupon_precheck('NAOEXISTE', 'novo@teste.com') as result`);
  assertEqual(missing.result.valid, false, 'inexistente');
  assertEqual(missing.result.reason, 'not_found', 'motivo');
  assertEqual(missing.result.email_available, true, 'e-mail disponível');

  const invalid = await one(`select public.coupon_precheck('!!', 'novo@teste.com') as result`);
  assertEqual(invalid.result.reason, 'invalid_code', 'código inválido');
});

await test('precheck limita tentativas por e-mail', async () => {
  await asAnon(db);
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

await resetRole(db);

const failed = results.filter((r) => !r.ok);
console.log(`\n${results.length - failed.length}/${results.length} testes SQL passaram.`);
if (failed.length) {
  for (const item of failed) {
    console.error(`- [${item.group}] ${item.name}: ${item.error}`);
  }
  process.exit(1);
}
