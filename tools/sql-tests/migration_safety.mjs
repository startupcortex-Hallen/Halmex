// Simula o deploy das 3 migrations no schema atual de producao:
// 1) aplica todas as migrations existentes EXCETO as 3 novas (baseline);
// 2) semeia dados representativos (lojas, usuarios, produtos, vendas, assinaturas,
//    pagamentos, reviews, pending_signups, VIP etc.);
// 3) aplica as 3 migrations novas na ordem 001000 -> 002000 -> 020000;
// 4) confirma que nenhum dado foi perdido/alterado e que os fluxos funcionam;
// 5) reaplica as 3 migrations na mesma ordem (idempotencia) e confirma de novo.

import {
  createBaseDatabase,
  applyMigration,
  migrationFiles,
  asUser,
  asService,
  expectError,
  assert,
  assertEqual,
} from './harness.mjs';

const NEW_MIGRATIONS = [
  '20261220001000_product_negotiation.sql',
  '20261220002000_product_negotiation_threads.sql',
  '20261220050000_integration_negotiation_security.sql',
];

const IDS = {
  ownerActive: '00000000-0000-4000-8000-000000000101',
  ownerExpired: '00000000-0000-4000-8000-000000000102',
  seller: '00000000-0000-4000-8000-000000000103',
  finance: '00000000-0000-4000-8000-000000000104',
  buyer: '00000000-0000-4000-8000-000000000105',
  storeActive: '10000000-0000-4000-8000-000000000101',
  storeExpired: '10000000-0000-4000-8000-000000000102',
  storeBuyer: '10000000-0000-4000-8000-000000000103',
  pActive: '20000000-0000-4000-8000-000000000101',
  pExpired: '20000000-0000-4000-8000-000000000102',
  pBuyer: '20000000-0000-4000-8000-000000000103',
  course: '30000000-0000-4000-8000-000000000101',
};

const results = [];
async function test(name, fn) {
  try {
    await fn();
    results.push({ name, ok: true });
    console.log(`  ok  ${name}`);
  } catch (error) {
    results.push({ name, ok: false, error: error?.message ?? String(error) });
    console.log(`FAIL  ${name}\n      ${error?.message ?? error}`);
  }
}

const db = await createBaseDatabase();
const allFiles = migrationFiles();
for (const file of allFiles) {
  if (NEW_MIGRATIONS.includes(file)) continue;
  await applyMigration(db, file);
}
console.log(
  `Baseline: ${allFiles.length - NEW_MIGRATIONS.length} migrations existentes aplicadas`,
);

const q = async (sql, params) => (await db.query(sql, params)).rows;
const one = async (sql, params) => (await q(sql, params))[0];

// ---------------------------------------------------------------------------
// Seed (usando apenas colunas existentes antes das 3 migrations)
// ---------------------------------------------------------------------------
await asService(db);
await db.exec(`
  insert into auth.users (id, email, raw_user_meta_data) values
    ('${IDS.ownerActive}', 'active@prod.com', '{"name":"Loja Ativa"}'),
    ('${IDS.ownerExpired}', 'expired@prod.com', '{"name":"Loja Vencida"}'),
    ('${IDS.seller}', 'seller@prod.com', '{"name":"Vendedor"}'),
    ('${IDS.finance}', 'finance@prod.com', '{"name":"Financeiro"}'),
    ('${IDS.buyer}', 'buyer@prod.com', '{"name":"Comprador"}');

  insert into public.stores (id, owner_id, name, slug, owner_name, is_public, plan_slug, plan_name) values
    ('${IDS.storeActive}', '${IDS.ownerActive}', 'Loja Ativa', 'loja-ativa', 'Loja Ativa', true, 'mensal', 'Mensal'),
    ('${IDS.storeExpired}', '${IDS.ownerExpired}', 'Loja Vencida', 'loja-vencida', 'Loja Vencida', true, 'mensal', 'Mensal'),
    ('${IDS.storeBuyer}', '${IDS.buyer}', 'Loja Compradora', 'loja-compradora', 'Comprador', true, 'mensal', 'Mensal');

  insert into public.store_members (store_id, user_id, role) values
    ('${IDS.storeActive}', '${IDS.ownerActive}', 'owner'),
    ('${IDS.storeActive}', '${IDS.seller}', 'seller'),
    ('${IDS.storeActive}', '${IDS.finance}', 'finance'),
    ('${IDS.storeExpired}', '${IDS.ownerExpired}', 'owner'),
    ('${IDS.storeBuyer}', '${IDS.buyer}', 'owner');

  insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
  select '${IDS.storeActive}', id, 'active', now() - interval '5 days', now() + interval '25 days', 'infinitepay'
  from public.plans where slug = 'mensal';
  insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
  select '${IDS.storeExpired}', id, 'active', now() - interval '40 days', now() - interval '10 days', 'infinitepay'
  from public.plans where slug = 'mensal';
  insert into public.subscriptions (store_id, plan_id, status, started_at, current_period_end, provider)
  select '${IDS.storeBuyer}', id, 'active', now() - interval '5 days', now() + interval '25 days', 'infinitepay'
  from public.plans where slug = 'mensal';

  insert into public.products (id, store_id, name, description, category, condition, cost_cents, price_cents, stock_quantity, status)
  values
    ('${IDS.pActive}', '${IDS.storeActive}', 'iPhone 13 Ativo', 'Produto legado', 'iPhone', 'Usado', 120000, 200000, 5, 'AVAILABLE'),
    ('${IDS.pExpired}', '${IDS.storeExpired}', 'iPhone 12 Vencida', 'Produto legado', 'iPhone', 'Usado', 90000, 150000, 3, 'AVAILABLE'),
    ('${IDS.pBuyer}', '${IDS.storeBuyer}', 'Notebook Comprador', 'Produto legado', 'Notebook', 'Usado', 80000, 140000, 2, 'AVAILABLE');

  insert into public.customers (store_id, name, phone)
  values ('${IDS.storeActive}', 'Cliente Legado', '21999990000');

  insert into public.payments (store_id, provider, provider_order_id, status, amount_cents, paid_at)
  values ('${IDS.storeActive}', 'infinitepay', 'legacy-payment-1', 'paid', 2000, now() - interval '5 days');

  insert into public.pending_signups (order_nsu, provider, purchase_type, email, amount_cents, status, environment)
  values ('halmex-legacy-pending', 'infinitepay', 'signup', 'pendente@prod.com', 2000, 'pending', 'production');

  insert into public.academy_courses (id, title, slug, status, is_free, price_cents)
  values ('${IDS.course}', 'Curso Legado', 'curso-legado', 'published', true, 0);
  insert into public.academy_enrollments (user_id, course_id, status)
  values ('${IDS.buyer}', '${IDS.course}', 'active');
  insert into public.academy_reviews (course_id, user_id, rating, comment, status)
  values ('${IDS.course}', '${IDS.buyer}', 5, 'Avaliação legada', 'hidden');

  insert into public.app_settings (key, value) values ('legacy_setting', '{"keep":true}'::jsonb);
  insert into public.notifications (store_id, kind, title, body) values ('${IDS.storeActive}', 'SYSTEM', 'Aviso legado', 'ok');
  insert into public.vip_supplier_purchases (user_id, amount_cents, status, provider, external_reference, environment, paid_at)
  values ('${IDS.buyer}', 10700, 'approved', 'infinitepay', 'legacy-vip-sandbox', 'sandbox', now());
  insert into public.marketplace_listings (store_id, product_id, source, title, description, price_cents, status, published_at)
  values ('${IDS.storeActive}', '${IDS.pActive}', 'HALMEX', 'iPhone 13 Ativo', 'Produto legado', 200000, 'PUBLISHED', now());
`);

// Venda legada registrada via create_sale (13 args) antes das migrations.
await asUser(db, IDS.ownerActive);
const legacySale = (
  await one(
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb,$12,$13) as sale`,
    [
      IDS.storeActive,
      null,
      'Cliente Legado',
      '21999990000',
      'CASH',
      'pickup',
      0,
      'venda legada',
      null,
      1,
      JSON.stringify([
        { product_id: IDS.pActive, product_name: 'iPhone 13 Ativo', quantity: 1, unit_price_cents: 200000 },
      ]),
      '2026-12-01T10:00:00Z',
      '99999999-0000-4000-8000-000000000001',
    ],
  )
).sale;
assert(legacySale?.id, 'venda legada criada');

// ---------------------------------------------------------------------------
// Snapshot de dados antes do deploy
// ---------------------------------------------------------------------------
const COUNT_TABLES = [
  'profiles', 'stores', 'store_members', 'subscriptions', 'payments',
  'products', 'customers', 'sales', 'sale_items', 'fiados',
  'fiado_installments', 'notifications', 'pending_signups',
  'academy_courses', 'academy_enrollments', 'academy_reviews',
  'app_settings', 'vip_supplier_purchases', 'financial_transactions',
  'inventory_movements', 'warranties',
];

async function counts() {
  const out = {};
  for (const table of COUNT_TABLES) {
    out[table] = (await one(`select count(*)::int as n from public.${table}`)).n;
  }
  return out;
}

async function checksums() {
  return {
    products: await q(
      `select id, store_id, name, cost_cents, price_cents, stock_quantity, status
       from public.products order by id`,
    ),
    stores: await q(
      `select id, owner_id, name, slug, plan_slug, plan_name, deleted_at
       from public.stores order by id`,
    ),
    subscriptions: await q(
      `select id, store_id, status, current_period_end, provider
       from public.subscriptions order by id`,
    ),
    sales: await q(
      `select id, store_id, total_cents, cost_cents, status, payment_type
       from public.sales order by id`,
    ),
    saleItems: await q(
      `select sale_id, product_id, quantity, unit_price_cents, unit_cost_cents
       from public.sale_items order by id`,
    ),
    payments: await q(
      `select id, store_id, status, amount_cents from public.payments order by id`,
    ),
    pending: await q(
      `select id, order_nsu, status, password_set_at from public.pending_signups order by id`,
    ),
    reviews: await q(
      `select id, course_id, user_id, rating, comment, status
       from public.academy_reviews order by id`,
    ),
    settings: await q(`select key, value from public.app_settings order by key`),
    vip: await q(
      `select id, user_id, status, provider, environment from public.vip_supplier_purchases order by id`,
    ),
    enrollments: await q(
      `select id, user_id, course_id, status from public.academy_enrollments order by id`,
    ),
    profiles: await q(
      `select user_id, name, email, role, is_platform_admin from public.profiles order by user_id`,
    ),
  };
}

await asService(db);
const beforeCounts = await counts();
const beforeChecksums = await checksums();
console.log('Snapshot inicial capturado');

// ---------------------------------------------------------------------------
// Aplica as 3 migrations na ordem de publicacao
// ---------------------------------------------------------------------------
for (const file of NEW_MIGRATIONS) {
  await applyMigration(db, file, { verbose: true });
}

await test('contagens de tabelas preservadas apos as 3 migrations', async () => {
  const after = await counts();
  assertEqual(after, beforeCounts, 'contagem de linhas igual antes/depois');
});

await test('conteudo das tabelas existentes preservado (checksums)', async () => {
  const after = await checksums();
  assertEqual(after, beforeChecksums, 'dados existentes inalterados');
});

await test('colunas novas sao aditivas com defaults seguros', async () => {
  await asService(db);
  const product = await one(
    `select negotiation_mode, trade_min_cash_cents, trade_accept_same_category,
            trade_accept_other_categories, trade_accept_custom_proposals, trade_notes
     from public.products where id = $1`,
    [IDS.pActive],
  );
  assertEqual(product.negotiation_mode, 'CASH_ONLY', 'default CASH_ONLY');
  assertEqual(product.trade_min_cash_cents, 0, 'default min cash 0');
  assertEqual(product.trade_accept_same_category, true, 'default same category');
  assertEqual(product.trade_notes, '', 'default notes');

  const pending = await one(
    `select password_token, password_set_at from public.pending_signups where order_nsu = 'halmex-legacy-pending'`,
  );
  assertEqual(pending.password_token, null, 'pedido legado sem token');
  assertEqual(pending.password_set_at, null, 'pedido legado segue pendente de senha');

  const review = await one(`select status from public.academy_reviews where user_id = $1`, [IDS.buyer]);
  assertEqual(review.status, 'hidden', 'review legada preservada como hidden');
});

await test('sobrecarga antiga de create_sale removida e nova sobrecarga unica ativa', async () => {
  await asService(db);
  const sigs = await q(`
    select p.oid::regprocedure::text as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'create_sale'
  `);
  assertEqual(sigs.length, 1, 'uma sobrecarga');
  assert(sigs[0].sig.includes('timestamp with time zone,uuid'), 'com idempotencia');
});

await test('loja com assinatura ativa continua vendendo e mantem idempotencia', async () => {
  await asUser(db, IDS.ownerActive);
  const items = JSON.stringify([
    { product_id: IDS.pActive, product_name: 'iPhone 13 Ativo', quantity: 1, unit_price_cents: 200000 },
  ]);
  const paid = (
    await one(
      `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb,$12,$13) as sale`,
      [IDS.storeActive, null, 'Cliente Novo', null, 'CASH', 'pickup', 0, '', null, 1, items, null, '99999999-0000-4000-8000-000000000002'],
    )
  ).sale;
  assertEqual(paid.total_cents, 200000, 'venda nova ok');
  const again = (
    await one(
      `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb,$12,$13) as sale`,
      [IDS.storeActive, null, 'Cliente Novo', null, 'CASH', 'pickup', 0, '', null, 1, items, null, '99999999-0000-4000-8000-000000000002'],
    )
  ).sale;
  assertEqual(again.id, paid.id, 'idempotencia preservada');
  assertEqual((await one(`select stock_quantity from public.products where id = $1`, [IDS.pActive])).stock_quantity, 3, 'baixa unica de estoque');
});

await test('loja com assinatura vencida: leitura/escrita bloqueadas pela RLS (040000) e dados preservados', async () => {
  await asUser(db, IDS.ownerExpired);
  const read = await q(`select id, name from public.products where store_id = $1`, [IDS.storeExpired]);
  assertEqual(read.length, 0, 'RLS subscription-aware bloqueia leitura de loja vencida');
  await expectError(
    db,
    `insert into public.products (store_id, name, price_cents) values ($1, 'novo', 100)`,
    [IDS.storeExpired],
    /row-level security/,
  );
  await expectError(
    db,
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb)`,
    [IDS.storeExpired, null, 'x', null, 'CASH', 'pickup', 0, '', null, 1, JSON.stringify([{ product_id: IDS.pExpired, product_name: 'x', quantity: 1, unit_price_cents: 100000 }])],
    /not allowed|subscription inactive/,
  );
  await asService(db);
  const preserved = await one(`select count(*)::int as n from public.products where store_id = $1`, [IDS.storeExpired]);
  assertEqual(preserved.n, 1, 'produto legado preservado no banco');
});

await test('permissoes legitimas preservadas: seller e finance editam produtos da loja ativa', async () => {
  await asUser(db, IDS.finance);
  await db.query(`update public.products set price_cents = 210000 where id = $1`, [IDS.pActive]);
  await asUser(db, IDS.seller);
  await db.query(`update public.products set description = 'atualizado' where id = $1`, [IDS.pActive]);
  await asService(db);
  const row = await one(`select price_cents, description from public.products where id = $1`, [IDS.pActive]);
  assertEqual(row.price_cents, 210000, 'finance atualizou');
  assertEqual(row.description, 'atualizado', 'seller atualizou');
});

await test('review legada nao pode ser republicada pelo aluno', async () => {
  await asUser(db, IDS.buyer);
  const updated = await one(
    `update public.academy_reviews set status = 'published', rating = 4 where course_id = $1 and user_id = $2 returning status, rating`,
    [IDS.course, IDS.buyer],
  );
  assertEqual(updated.status, 'hidden', 'status preservado');
  assertEqual(updated.rating, 4, 'nota editavel pelo dono');
});

await test('negociacao funciona sobre os dados legados (venda/produtos intactos)', async () => {
  await asUser(db, IDS.buyer);
  const res = await one(
    `select public.submit_product_proposal($1,'CASH',null,null,'','','','Usado',0,'[]'::jsonb,150000,'proposta pos-deploy') as p`,
    [IDS.pActive],
  );
  const proposal = res.p;
  assertEqual(proposal.status, 'PENDING', 'proposta criada');
  assertEqual(proposal.thread_id, proposal.id, 'thread');
  await asUser(db, IDS.ownerActive);
  const counter = (
    await one(
      `select public.counter_product_proposal($1,'CASH',null,null,'','','','Usado',0,'[]'::jsonb,180000,'contra') as p`,
      [proposal.id],
    )
  ).p;
  assertEqual(counter.offer_round, 2, 'contraproposta');
  await asUser(db, IDS.buyer);
  await db.query(`select public.respond_product_proposal($1,'ACCEPTED','ok')`, [counter.id]);
  await asService(db);
  const final = await one(`select status from public.product_proposals where id = $1`, [counter.id]);
  assertEqual(final.status, 'ACCEPTED', 'aceita');
  const vip = await one(`select public.vip_suppliers_has_access() as v`);
  assertEqual(vip.v, false, 'admin service nao tem acesso VIP');
});

// ---------------------------------------------------------------------------
// Idempotencia: reaplicar as 3 migrations na mesma ordem
// ---------------------------------------------------------------------------
for (const file of NEW_MIGRATIONS) {
  await applyMigration(db, file);
}

await test('reaplicar 001000 -> 002000 -> 050000 mantem dados e funcoes novas', async () => {
  await asService(db);
  const after = await counts();
  assertEqual(after.pending_signups, beforeCounts.pending_signups, 'pending preservado');
  assertEqual(after.academy_reviews, beforeCounts.academy_reviews, 'reviews preservadas');
  assertEqual(after.sales >= beforeCounts.sales, true, 'vendas preservadas');
  const counter = await one(
    `select count(*)::int as n from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = 'counter_product_proposal'`,
  );
  assertEqual(counter.n, 1, 'counter_product_proposal ativa apos reaplicacao');
  const events = await one(`select count(*)::int as n from public.product_proposal_events`);
  assert(events.n >= 1, 'eventos preservados');
});

const failed = results.filter((r) => !r.ok);
console.log(`\n${results.length - failed.length}/${results.length} verificacoes de seguranca de migration passaram`);
if (failed.length) {
  for (const item of failed) console.log(` - ${item.name}: ${item.error}`);
}
await db.close();
process.exit(failed.length ? 1 : 0);
