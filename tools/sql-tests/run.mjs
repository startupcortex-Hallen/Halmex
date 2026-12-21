import {
  createDatabase,
  asUser,
  asAnon,
  asService,
  expectError,
  assert,
  assertEqual,
} from './harness.mjs';

const IDS = {
  admin: '00000000-0000-4000-8000-000000000001',
  sellerOwner: '00000000-0000-4000-8000-000000000002',
  sellerMember: '00000000-0000-4000-8000-000000000003',
  finance: '00000000-0000-4000-8000-000000000004',
  buyer: '00000000-0000-4000-8000-000000000005',
  outsider: '00000000-0000-4000-8000-000000000006',
  stranger: '00000000-0000-4000-8000-000000000007',
  storeS: '10000000-0000-4000-8000-000000000001',
  storeB: '10000000-0000-4000-8000-000000000002',
  storeM: '10000000-0000-4000-8000-000000000003',
  pTradeOnly: '20000000-0000-4000-8000-000000000001',
  pTradePlusCash: '20000000-0000-4000-8000-000000000002',
  pOpen: '20000000-0000-4000-8000-000000000003',
  pCash: '20000000-0000-4000-8000-000000000004',
  pPrivate: '20000000-0000-4000-8000-000000000005',
  pBuyerOwn: '20000000-0000-4000-8000-000000000011',
  pBuyerOther: '20000000-0000-4000-8000-000000000012',
  pBuyerSold: '20000000-0000-4000-8000-000000000013',
  course1: '30000000-0000-4000-8000-000000000001',
  course2: '30000000-0000-4000-8000-000000000002',
};

const results = [];
let currentGroup = '';

function group(name) {
  currentGroup = name;
}

async function test(name, fn) {
  try {
    await fn();
    results.push({ group: currentGroup, name, ok: true });
    console.log(`  ok  ${name}`);
  } catch (error) {
    results.push({ group: currentGroup, name, ok: false, error: error?.message ?? String(error) });
    console.log(`FAIL  ${name}\n      ${error?.message ?? error}`);
  }
}

const { db, applied } = await createDatabase();
console.log(`Migrations applied: ${applied.length}`);

async function rows(sql, params) {
  return (await db.query(sql, params)).rows;
}

async function one(sql, params) {
  const list = await rows(sql, params);
  return list[0];
}

async function seed() {
  await asService(db);
  await db.exec(`
    insert into auth.users (id, email, raw_user_meta_data) values
      ('${IDS.admin}', 'admin@teste.com', '{"name":"Admin"}'),
      ('${IDS.sellerOwner}', 'owner@teste.com', '{"name":"Dono"}'),
      ('${IDS.sellerMember}', 'seller@teste.com', '{"name":"Vendedor"}'),
      ('${IDS.finance}', 'finance@teste.com', '{"name":"Financeiro"}'),
      ('${IDS.buyer}', 'buyer@teste.com', '{"name":"Comprador"}'),
      ('${IDS.outsider}', 'outsider@teste.com', '{"name":"Outro"}'),
      ('${IDS.stranger}', 'stranger@teste.com', '{"name":"Estranho"}');

    update public.profiles set is_platform_admin = true where user_id = '${IDS.admin}';
    update public.profiles set phone = '21999990000' where user_id = '${IDS.buyer}';

    insert into public.stores (id, owner_id, name, slug, owner_name, is_public, plan_slug, plan_name) values
      ('${IDS.storeS}', '${IDS.sellerOwner}', 'Loja S', 'loja-s', 'Dono', true, 'mensal', 'Mensal'),
      ('${IDS.storeB}', '${IDS.buyer}', 'Loja B', 'loja-b', 'Comprador', true, 'mensal', 'Mensal'),
      ('${IDS.storeM}', '${IDS.sellerOwner}', 'Loja M', 'loja-m', 'Dono', false, 'mensal', 'Mensal');

    insert into public.store_members (store_id, user_id, role) values
      ('${IDS.storeS}', '${IDS.sellerOwner}', 'owner'),
      ('${IDS.storeS}', '${IDS.sellerMember}', 'seller'),
      ('${IDS.storeS}', '${IDS.finance}', 'finance'),
      ('${IDS.storeB}', '${IDS.buyer}', 'owner');

    insert into public.subscriptions (store_id, plan_id, status, current_period_end)
    select '${IDS.storeS}', id, 'active', now() + interval '30 days' from public.plans where slug = 'mensal';
    insert into public.subscriptions (store_id, plan_id, status, current_period_end)
    select '${IDS.storeB}', id, 'active', now() + interval '30 days' from public.plans where slug = 'mensal';
    insert into public.subscriptions (store_id, plan_id, status, current_period_end)
    select '${IDS.storeM}', id, 'active', now() + interval '30 days' from public.plans where slug = 'mensal';

    insert into public.products
      (id, store_id, name, description, category, condition, cost_cents, price_cents, stock_quantity, status,
       image_url, image_urls, negotiation_mode, trade_min_cash_cents, trade_accept_same_category,
       trade_accept_other_categories, trade_accepted_categories)
    values
      ('${IDS.pTradeOnly}', '${IDS.storeS}', 'iPhone 13 Troca', 'Troca apenas', 'iPhone', 'Usado', 100000, 200000, 2, 'AVAILABLE',
       'https://img/trade.jpg', '["https://img/trade.jpg"]', 'TRADE_ONLY', 50000, true, false, '[]'::jsonb),
      ('${IDS.pTradePlusCash}', '${IDS.storeS}', 'iPhone 14 Torna', 'Troca + dinheiro', 'iPhone', 'Usado', 150000, 300000, 1, 'AVAILABLE',
       'https://img/torna.jpg', '[]'::jsonb, 'TRADE_PLUS_CASH', 50000, true, false, '["Android"]'::jsonb),
      ('${IDS.pOpen}', '${IDS.storeS}', 'Notebook Aberto', 'Aceita tudo', 'Notebook', 'Usado', 50000, 100000, 3, 'AVAILABLE',
       'https://img/open.jpg', '[]'::jsonb, 'OPEN_TO_OFFERS', 0, true, true, '[]'::jsonb),
      ('${IDS.pCash}', '${IDS.storeS}', 'Fone Cash', 'Somente dinheiro', 'Fone', 'Novo', 10000, 150000, 1, 'AVAILABLE',
       'https://img/cash.jpg', '[]'::jsonb, 'CASH_ONLY', 0, true, true, '[]'::jsonb),
      ('${IDS.pPrivate}', '${IDS.storeM}', 'Produto privado', '', 'Fone', 'Novo', 1000, 5000, 1, 'AVAILABLE',
       null, '[]'::jsonb, 'CASH_ONLY', 0, true, true, '[]'::jsonb);

    insert into public.products
      (id, store_id, name, description, category, condition, cost_cents, price_cents, stock_quantity, status,
       image_url, image_urls)
    values
      ('${IDS.pBuyerOwn}', '${IDS.storeB}', 'iPhone 12 do comprador', 'Meu produto', 'iPhone', 'Usado', 40000, 80000, 1, 'AVAILABLE',
       'https://img/buyer.jpg', '["https://img/buyer.jpg"]'),
      ('${IDS.pBuyerOther}', '${IDS.storeB}', 'Notebook do comprador', 'Outro', 'Notebook', 'Usado', 40000, 70000, 1, 'AVAILABLE',
       'https://img/buyer2.jpg', '[]'::jsonb),
      ('${IDS.pBuyerSold}', '${IDS.storeB}', 'Vendido', 'Indisponivel', 'iPhone', 'Usado', 40000, 70000, 0, 'SOLD',
       null, '[]'::jsonb);

    insert into public.marketplace_listings (store_id, product_id, source, title, description, price_cents, status, published_at)
    values ('${IDS.storeS}', '${IDS.pOpen}', 'HALMEX', 'Notebook Aberto', 'Aceita tudo', 100000, 'PUBLISHED', now());

    insert into public.academy_courses (id, created_by, title, slug, status, is_free, price_cents)
    values
      ('${IDS.course1}', '${IDS.admin}', 'Curso 1', 'curso-1', 'published', true, 0),
      ('${IDS.course2}', '${IDS.admin}', 'Curso 2', 'curso-2', 'published', true, 0);

    insert into public.academy_enrollments (user_id, course_id, status) values
      ('${IDS.buyer}', '${IDS.course1}', 'active');
  `);
}

await seed();

const submitSql = `select public.submit_product_proposal(
  $1, $2, $3, $4, $5, $6, $7, $8, $9, $10::jsonb, $11, $12
) as result`;

function submitParams(overrides = {}) {
  const base = {
    productId: IDS.pOpen,
    offerType: 'CASH',
    offeredProductId: null,
    offeredSource: null,
    offeredName: '',
    offeredDescription: '',
    offeredCategory: '',
    offeredCondition: 'Usado',
    offeredEstimatedCents: 0,
    offeredImages: [],
    cashCents: 90000,
    message: 'Oferta de teste',
    ...overrides,
  };
  return [
    base.productId,
    base.offerType,
    base.offeredProductId,
    base.offeredSource,
    base.offeredName,
    base.offeredDescription,
    base.offeredCategory,
    base.offeredCondition,
    base.offeredEstimatedCents,
    JSON.stringify(base.offeredImages),
    base.cashCents,
    base.message,
  ];
}

const counterSql = `select public.counter_product_proposal(
  $1, $2, $3, $4, $5, $6, $7, $8, $9, $10::jsonb, $11, $12
) as result`;

// ---------------------------------------------------------------------------
group('Negociação — envio de propostas');
// ---------------------------------------------------------------------------

await test('TRADE_ONLY aceita proposta somente troca mesmo com torna mínima configurada (bug corrigido)', async () => {
  await asUser(db, IDS.buyer);
  const res = await one(submitSql, submitParams({
    productId: IDS.pTradeOnly,
    offerType: 'TRADE',
    offeredProductId: IDS.pBuyerOwn,
    offeredSource: 'HALMEX',
    cashCents: 0,
    message: 'Troca direta',
  }));
  const proposal = res.result;
  assertEqual(proposal.offer_type, 'TRADE', 'offer_type');
  assertEqual(proposal.cash_cents, 0, 'cash_cents zerado em TRADE');
  assertEqual(proposal.offered_product_source, 'HALMEX', 'source');
  assertEqual(proposal.offered_product_id, IDS.pBuyerOwn, 'offered product id');
  assertEqual(proposal.offered_product_estimated_cents, 80000, 'estimado vem do produto');
  assertEqual(proposal.sender_role, 'BUYER', 'sender_role');
  assertEqual(proposal.offer_round, 1, 'offer_round');
  assertEqual(proposal.thread_id, proposal.id, 'thread_id raiz = id');
  assertEqual(proposal.status, 'PENDING', 'status');
  assert(Array.isArray(proposal.offered_product_image_urls) && proposal.offered_product_image_urls.length === 1, 'imagens herdadas do produto');
  assertEqual(proposal.offered_product_image_urls[0], 'https://img/buyer.jpg', 'imagem do produto oferecido');
  assertEqual(proposal.offered_product_category, 'iPhone', 'categoria');
});

await test('TRADE_ONLY rejeita oferta em dinheiro', async () => {
  await asUser(db, IDS.stranger);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradeOnly,
    offerType: 'CASH',
    cashCents: 150000,
  }), /only accepts trade/);
});

await test('proposta duplicada pendente para o mesmo produto é bloqueada', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradeOnly,
    offerType: 'TRADE',
    offeredProductId: IDS.pBuyerOwn,
    offeredSource: 'HALMEX',
    cashCents: 0,
  }), /pending_proposal_exists/);
});

await test('proposta para o próprio produto é bloqueada', async () => {
  await asUser(db, IDS.sellerOwner);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pOpen,
    offerType: 'CASH',
    cashCents: 10000,
  }), /cannot propose to your own product/);
});

await test('anônimo não consegue enviar proposta', async () => {
  await asAnon(db);
  await expectError(db, submitSql, submitParams({}), /permission denied|not authenticated/);
});

await test('proposta com torna abaixo do mínimo é rejeitada', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradePlusCash,
    offerType: 'TRADE_PLUS_CASH',
    offeredProductId: IDS.pBuyerOwn,
    offeredSource: 'HALMEX',
    cashCents: 10000,
  }), /minimum cash amount/);
});

await test('categoria fora das aceitas é rejeitada', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradePlusCash,
    offerType: 'TRADE_PLUS_CASH',
    offeredProductId: IDS.pBuyerOther,
    offeredSource: 'HALMEX',
    cashCents: 60000,
  }), /category is not accepted/);
});

await test('produto oferecido vendido/indisponível é rejeitado', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradePlusCash,
    offerType: 'TRADE_PLUS_CASH',
    offeredProductId: IDS.pBuyerSold,
    offeredSource: 'HALMEX',
    cashCents: 60000,
  }), /offered product is not available/);
});

await test('produto de outra loja como HALMEX é rejeitado', async () => {
  await asUser(db, IDS.outsider);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradePlusCash,
    offerType: 'TRADE_PLUS_CASH',
    offeredProductId: IDS.pBuyerOwn,
    offeredSource: 'HALMEX',
    cashCents: 60000,
  }), /must belong to your store/);
});

await test('produto externo exige foto e nome', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, submitSql, submitParams({
    productId: IDS.pTradePlusCash,
    offerType: 'TRADE_PLUS_CASH',
    offeredSource: 'EXTERNAL',
    offeredName: 'iPhone 11 externo',
    offeredCategory: 'iPhone',
    offeredEstimatedCents: 120000,
    offeredImages: [],
    cashCents: 60000,
  }), /at least one photo/);
});

await test('produto externo válido é aceito e não guarda offered_product_id', async () => {
  await asUser(db, IDS.buyer);
  const res = await one(submitSql, submitParams({
    productId: IDS.pTradePlusCash,
    offerType: 'TRADE_PLUS_CASH',
    offeredSource: 'EXTERNAL',
    offeredName: 'iPhone 11 externo',
    offeredDescription: 'Bateria 90%',
    offeredCategory: 'iPhone',
    offeredEstimatedCents: 120000,
    offeredImages: ['https://img/ext.jpg'],
    cashCents: 60000,
    message: 'Tenho fotos',
  }));
  const proposal = res.result;
  assertEqual(proposal.offered_product_source, 'EXTERNAL', 'source');
  assertEqual(proposal.offered_product_id, null, 'offered_product_id nulo');
  assertEqual(proposal.difference_cents, 120000, 'diferença 300000 - 180000');
});

await test('OPEN_TO_OFFERS aceita dinheiro puro', async () => {
  await asUser(db, IDS.buyer);
  const res = await one(submitSql, submitParams({
    productId: IDS.pOpen,
    offerType: 'CASH',
    cashCents: 95000,
    message: 'Pago à vista',
  }));
  assertEqual(res.result.offer_type, 'CASH', 'tipo');
  assertEqual(res.result.offered_product_name, '', 'sem produto');
});

await test('oferta em dinheiro para CASH_ONLY funciona em outra loja/usuário', async () => {
  await asUser(db, IDS.outsider);
  const res = await one(submitSql, submitParams({
    productId: IDS.pCash,
    offerType: 'CASH',
    cashCents: 140000,
  }));
  assertEqual(res.result.status, 'PENDING', 'status');
});

// ---------------------------------------------------------------------------
group('Negociação — resposta, contraproposta e cancelamento');
// ---------------------------------------------------------------------------

let openProposal;
let openCounter;

await test('comprador não pode aceitar a própria proposta', async () => {
  await asService(db);
  openProposal = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pOpen],
  ));
  assert(openProposal, 'proposta do pOpen existe');
  await asUser(db, IDS.buyer);
  await expectError(db, `select public.respond_product_proposal($1, 'ACCEPTED', 'ok')`, [openProposal.id], /not allowed/);
});

await test('financeiro não pode responder proposta (papel sem permissão)', async () => {
  await asUser(db, IDS.finance);
  await expectError(db, `select public.respond_product_proposal($1, 'ACCEPTED', 'ok')`, [openProposal.id], /not allowed/);
});

await test('vendedor cria contraproposta válida e proposta original vira COUNTERED', async () => {
  await asUser(db, IDS.sellerMember);
  const res = await one(counterSql, [
    openProposal.id, 'CASH', null, null, '', '', '', 'Usado', 0, '[]', 100000, 'Faço por 100 mil',
  ]);
  openCounter = res.result;
  assertEqual(openCounter.parent_proposal_id, openProposal.id, 'parent');
  assertEqual(openCounter.thread_id, openProposal.thread_id, 'thread preservada');
  assertEqual(openCounter.sender_role, 'SELLER', 'sender_role SELLER');
  assertEqual(openCounter.offer_round, 2, 'offer_round 2');
  assertEqual(openCounter.status, 'PENDING', 'status counter');
  assertEqual(openCounter.cash_cents, 100000, 'novo valor');
  assertEqual(openCounter.buyer_user_id, IDS.buyer, 'comprador preservado');

  await asService(db);
  const original = await one(`select status from public.product_proposals where id = $1`, [openProposal.id]);
  assertEqual(original.status, 'COUNTERED', 'original COUNTERED');
  const events = await rows(
    `select event_type, actor_role from public.product_proposal_events where thread_id = $1 order by created_at, event_type`,
    [openProposal.thread_id],
  );
  const types = events.map((e) => e.event_type);
  assert(types.includes('CREATED') && types.includes('COUNTERED'), `eventos ${JSON.stringify(types)}`);
  const buyerNotif = await one(
    `select count(*)::int as n from public.notifications where store_id = $1 and user_id = $2 and kind = 'PROPOSAL'`,
    [IDS.storeB, IDS.buyer],
  );
  assert(buyerNotif.n >= 1, 'comprador notificado da contraproposta');
});

await test('proposta já respondida não aceita nova resposta', async () => {
  await asUser(db, IDS.sellerMember);
  await expectError(db, `select public.respond_product_proposal($1, 'REJECTED', '')`, [openProposal.id], /already answered/);
});

await test('comprador aceita contraproposta do vendedor e vendedor é notificado', async () => {
  await asUser(db, IDS.buyer);
  await db.query(`select public.respond_product_proposal($1, 'ACCEPTED', 'Fechado')`, [openCounter.id]);
  await asService(db);
  const row = await one(`select status, response_message from public.product_proposals where id = $1`, [openCounter.id]);
  assertEqual(row.status, 'ACCEPTED', 'status aceita');
  assertEqual(row.response_message, 'Fechado', 'mensagem');
  const events = await rows(
    `select event_type, actor_role from public.product_proposal_events where proposal_id = $1`,
    [openCounter.id],
  );
  assert(events.some((e) => e.event_type === 'ACCEPTED' && e.actor_role === 'BUYER'), 'evento ACCEPTED pelo BUYER');
  const sellerNotif = await one(
    `select count(*)::int as n from public.notifications where store_id = $1 and kind = 'PROPOSAL' and title ilike '%contraproposta%'`,
    [IDS.storeS],
  );
  assert(sellerNotif.n >= 1, 'loja notificada');
});

await test('contraproposta do vendedor não pode usar produto HALMEX e não exige foto', async () => {
  await asService(db);
  const target = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pTradePlusCash],
  ));
  assert(target, 'proposta pendente em pTradePlusCash');

  await asUser(db, IDS.sellerOwner);
  await expectError(db, counterSql, [
    target.id, 'TRADE_PLUS_CASH', IDS.pBuyerOwn, 'HALMEX', '', '', '', 'Usado', 0, '[]', 60000, 'x',
  ], /describe the expected product/);

  const res = await one(counterSql, [
    target.id, 'TRADE_PLUS_CASH', null, 'EXTERNAL', 'iPhone 11 externo', 'Aceito', 'iPhone', 'Usado',
    120000, '[]', 90000, 'Preciso de 90 mil',
  ]);
  assertEqual(res.result.sender_role, 'SELLER', 'contraproposta vendedor');
  assertEqual(res.result.offer_round, 2, 'rodada 2');
  assertEqual(res.result.offered_product_name, 'iPhone 11 externo', 'nome mantido');
  assertEqual(res.result.cash_cents, 90000, 'torna');
});

await test('comprador pode contracontrapropor com produto HALMEX e rodada avança', async () => {
  await asService(db);
  const pending = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pTradePlusCash],
  ));
  await asUser(db, IDS.buyer);
  const res = await one(counterSql, [
    pending.id, 'TRADE_PLUS_CASH', IDS.pBuyerOwn, 'HALMEX', '', '', '', 'Usado', 0, '[]', 90000, 'Meu iPhone 12 + 90 mil',
  ]);
  assertEqual(res.result.sender_role, 'BUYER', 'volta para BUYER');
  assertEqual(res.result.offer_round, 3, 'rodada 3');
  assertEqual(res.result.offered_product_id, IDS.pBuyerOwn, 'produto HALMEX');
});

await test('comprador não pode cancelar contraproposta enviada pelo vendedor', async () => {
  await asService(db);
  const pending = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pTradePlusCash],
  ));
  // pendente atual é do comprador; cria um cenário em pOpen? usamos pCash (outsider -> seller counter)
  const cashPending = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pCash],
  ));
  await asUser(db, IDS.sellerOwner);
  const counter = (await one(counterSql, [
    cashPending.id, 'CASH', null, null, '', '', '', 'Usado', 0, '[]', 150000, 'Valor cheio',
  ])).result;
  await asUser(db, IDS.outsider);
  await expectError(db, `select public.cancel_product_proposal($1)`, [counter.id], /not allowed/);
  // vendedor pode cancelar a própria contraproposta
  await asUser(db, IDS.sellerOwner);
  await db.query(`select public.cancel_product_proposal($1)`, [counter.id]);
  await asService(db);
  assertEqual((await one(`select status from public.product_proposals where id = $1`, [counter.id])).status, 'CANCELED', 'cancelada');
  assert(pending, 'sanity');
});

await test('comprador cancela a própria proposta pendente', async () => {
  await asService(db);
  const pending = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pTradePlusCash],
  ));
  await asUser(db, IDS.buyer);
  await db.query(`select public.cancel_product_proposal($1)`, [pending.id]);
  await asService(db);
  assertEqual((await one(`select status from public.product_proposals where id = $1`, [pending.id])).status, 'CANCELED', 'cancelada');
});

await test('vendedor rejeita proposta pendente', async () => {
  await asService(db);
  const pending = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pCash],
  ));
  // proposta do outsider foi countered e a contraproposta cancelada; nada pendente em pCash
  assert(!pending, 'sem pendência em pCash');
  const trade = (await one(
    `select * from public.product_proposals where product_id = $1 and status = 'PENDING'`,
    [IDS.pTradeOnly],
  ));
  await asUser(db, IDS.sellerOwner);
  await db.query(`select public.respond_product_proposal($1, 'REJECTED', 'Não aceito')`, [trade.id]);
  await asService(db);
  assertEqual((await one(`select status from public.product_proposals where id = $1`, [trade.id])).status, 'REJECTED', 'rejeitada');
});

// ---------------------------------------------------------------------------
group('Negociação — RLS e histórico');
// ---------------------------------------------------------------------------

await test('propostas e eventos só são visíveis para participantes', async () => {
  await asUser(db, IDS.stranger);
  const strangerProposals = await one(`select count(*)::int as n from public.product_proposals`);
  assertEqual(strangerProposals.n, 0, 'estranho não vê propostas alheias');
  const strangerEvents = await one(`select count(*)::int as n from public.product_proposal_events`);
  assertEqual(strangerEvents.n, 0, 'estranho não vê eventos');

  await asUser(db, IDS.buyer);
  const buyerProposals = await one(`select count(*)::int as n from public.product_proposals`);
  assert(buyerProposals.n >= 3, 'comprador vê seus threads');
  const buyerEvents = await one(`select count(*)::int as n from public.product_proposal_events`);
  assert(buyerEvents.n >= 3, 'comprador vê eventos dos seus threads');

  await asUser(db, IDS.sellerMember);
  const sellerProposals = await one(`select count(*)::int as n from public.product_proposals`);
  assert(sellerProposals.n >= 3, 'vendedor vê propostas da loja');
});

await test('escrita direta em propostas/eventos é negada', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, `insert into public.product_proposal_events (thread_id, store_id, buyer_user_id, event_type) values ($1, $2, $3, 'CREATED')`,
    [openProposal.thread_id, IDS.storeS, IDS.buyer], /permission denied/);
  await expectError(db, `update public.product_proposals set status = 'ACCEPTED' where id = $1`,
    [openCounter.id], /permission denied/);
});

await test('detalhe de negociação é público para loja pública e nulo para loja privada', async () => {
  await asAnon(db);
  const pub = await one(`select public.product_negotiation_detail($1) as d`, [IDS.pOpen]);
  assert(pub.d && pub.d.product_id === IDS.pOpen, 'produto público visível');
  assert(pub.d.store_whatsapp !== undefined, 'campos de negociação presentes');
  const priv = await one(`select public.product_negotiation_detail($1) as d`, [IDS.pPrivate]);
  assertEqual(priv.d, null, 'loja privada oculta para anônimo');
});

await test('marketplace_feed exige autenticação e calcula is_mine', async () => {
  await asAnon(db);
  await expectError(db, `select * from public.marketplace_feed(10, 0)`, [], /permission denied/);
  await asUser(db, IDS.buyer);
  const feed = await rows(`select * from public.marketplace_feed(10, 0)`);
  const item = feed.find((row) => row.product_id === IDS.pOpen);
  assert(item, 'listing no feed');
  assertEqual(item.is_mine, false, 'não é do comprador');
  await asUser(db, IDS.sellerMember);
  const sellerFeed = await rows(`select * from public.marketplace_feed(10, 0)`);
  const own = sellerFeed.find((row) => row.product_id === IDS.pOpen);
  assertEqual(own.is_mine, true, 'vendedor reconhece anúncio como seu');
});

// ---------------------------------------------------------------------------
group('Segurança — P0');
// ---------------------------------------------------------------------------

await test('VIP: compra sandbox não libera; produção libera', async () => {
  await asService(db);
  await db.query(
    `insert into public.vip_supplier_purchases (user_id, amount_cents, status, provider, external_reference, environment, paid_at)
     values ($1, 10700, 'approved', 'infinitepay', 'ref-sandbox', 'sandbox', now())`,
    [IDS.outsider],
  );
  await asUser(db, IDS.outsider);
  let access = await one(`select public.vip_suppliers_has_access() as v`);
  assertEqual(access.v, false, 'sandbox não libera');
  await asService(db);
  await db.query(`update public.vip_supplier_purchases set environment = 'production' where external_reference = 'ref-sandbox'`);
  await asUser(db, IDS.outsider);
  access = await one(`select public.vip_suppliers_has_access() as v`);
  assertEqual(access.v, true, 'produção libera');
  await asService(db);
  await db.query(`update public.vip_supplier_purchases set provider = 'kiwify' where external_reference = 'ref-sandbox'`);
  await asUser(db, IDS.outsider);
  access = await one(`select public.vip_suppliers_has_access() as v`);
  assertEqual(access.v, false, 'provedor desconhecido não libera');
});

await test('app_settings não é legível por usuário comum nem anônimo', async () => {
  await asService(db);
  await db.query(`insert into public.app_settings (key, value) values ('secret_key', '{"token":"abc"}'::jsonb) on conflict (key) do nothing`);
  await asUser(db, IDS.buyer);
  assertEqual((await one(`select count(*)::int as n from public.app_settings`)).n, 0, 'usuário comum não lê');
  await asAnon(db);
  assertEqual((await one(`select count(*)::int as n from public.app_settings`)).n, 0, 'anônimo não lê');
  await asUser(db, IDS.admin);
  assertEqual((await one(`select count(*)::int as n from public.app_settings`)).n, 1, 'admin lê');
});

await test('marketplace_listings não é legível por anônimo', async () => {
  await asAnon(db);
  assertEqual((await one(`select count(*)::int as n from public.marketplace_listings`)).n, 0, 'anônimo não lê listings');
  await asUser(db, IDS.buyer);
  assert((await one(`select count(*)::int as n from public.marketplace_listings`)).n >= 1, 'logado lê listings');
});

await test('marketplace_listings não aceita escrita direta', async () => {
  await asUser(db, IDS.sellerOwner);
  await expectError(db,
    `insert into public.marketplace_listings (store_id, product_id, title, price_cents, status) values ($1, $2, 'x', 100, 'PUBLISHED')`,
    [IDS.storeS, IDS.pCash], /row-level security/);
});

await test('storage: propostas podem subir em proposals/<uid>/ e produto por membro da loja', async () => {
  await asUser(db, IDS.buyer);
  await db.query(
    `insert into storage.objects (bucket_id, name, owner) values ('product-images', $1, $2)`,
    [`proposals/${IDS.buyer}/foto.jpg`, IDS.buyer],
  );
  await expectError(db,
    `insert into storage.objects (bucket_id, name, owner) values ('product-images', $1, $2)`,
    [`proposals/${IDS.outsider}/foto.jpg`, IDS.buyer], /row-level security/);

  await asUser(db, IDS.sellerMember);
  await db.query(
    `insert into storage.objects (bucket_id, name, owner) values ('product-images', $1, $2)`,
    [`${IDS.storeS}/products/foto.jpg`, IDS.sellerMember],
  );
  await expectError(db,
    `insert into storage.objects (bucket_id, name, owner) values ('product-images', $1, $2)`,
    [`${IDS.storeB}/products/foto.jpg`, IDS.sellerMember], /row-level security/);
  await expectError(db,
    `insert into storage.objects (bucket_id, name, owner) values ('product-images', 'pasta-invalida/foto.jpg', $1)`,
    [IDS.sellerMember], /row-level security/);
});

await test('pending_signups é inacessível para clientes e tem password_token', async () => {
  await asUser(db, IDS.buyer);
  await expectError(db, `select * from public.pending_signups`, [], /permission denied/);
  await asService(db);
  const col = await one(
    `select 1 as ok from information_schema.columns where table_schema='public' and table_name='pending_signups' and column_name='password_token'`,
  );
  assert(col, 'coluna password_token existe');
});

await test('academy_reviews: aluno não altera status nem course_id da avaliação', async () => {
  await asUser(db, IDS.buyer);
  const inserted = await one(
    `insert into public.academy_reviews (course_id, user_id, rating, comment, status)
     values ($1, $2, 5, 'Ótimo', 'hidden') returning id, status`,
    [IDS.course1, IDS.buyer],
  );
  assertEqual(inserted.status, 'published', 'status forçado para published no insert');
  const updated = await one(
    `update public.academy_reviews set status = 'hidden', course_id = $1, rating = 4 where id = $2 returning status, course_id, rating`,
    [IDS.course2, inserted.id],
  );
  assertEqual(updated.status, 'published', 'status protegido');
  assertEqual(updated.course_id, IDS.course1, 'course_id protegido');
  assertEqual(updated.rating, 4, 'nota editável pelo dono');
});

// ---------------------------------------------------------------------------
group('Integridade — P1');
// ---------------------------------------------------------------------------

await test('vendas não aceitam escrita direta pelo cliente', async () => {
  await asUser(db, IDS.sellerMember);
  await expectError(db,
    `insert into public.sales (store_id, customer_name, payment_type, status, total_cents) values ($1, 'x', 'CASH', 'COMPLETED', 100)`,
    [IDS.storeS], /row-level security/);
  await expectError(db,
    `insert into public.sale_items (sale_id, product_name, quantity) values (gen_random_uuid(), 'x', 1)`,
    [], /row-level security/);
});

await test('financeiro mantém acesso legítimo a produtos (compatibilidade)', async () => {
  await asUser(db, IDS.finance);
  const inserted = await one(
    `insert into public.products (store_id, name, price_cents) values ($1, 'Produto Financeiro', 100) returning id`,
    [IDS.storeS],
  );
  const upd = await rows(`update public.products set price_cents = 200 where id = $1 returning id`, [inserted.id]);
  assertEqual(upd.length, 1, 'finance atualiza produto da própria loja');
  const read = await rows(`select id from public.products where id = $1`, [IDS.pOpen]);
  assertEqual(read.length, 1, 'finance lê produtos');
  await asService(db);
  await db.query(`delete from public.products where id = $1`, [inserted.id]);
});

await test('vendedor cria e atualiza produto com assinatura ativa', async () => {
  await asUser(db, IDS.sellerMember);
  const inserted = await one(
    `insert into public.products (store_id, name, price_cents, category, negotiation_mode) values ($1, 'Produto Vendedor', 5000, 'Fone', 'OPEN_TO_OFFERS') returning id`,
    [IDS.storeS],
  );
  const updated = await one(`update public.products set price_cents = 6000 where id = $1 returning price_cents`, [inserted.id]);
  assertEqual(updated.price_cents, 6000, 'update ok');
  // limpa para não afetar contagens
  await asService(db);
  await db.query(`delete from public.products where id = $1`, [inserted.id]);
});

await test('create_sale tem apenas a sobrecarga segura (idempotente)', async () => {
  await asService(db);
  const sigs = await rows(`
    select p.oid::regprocedure::text as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'create_sale'
  `);
  assertEqual(sigs.length, 1, 'apenas uma sobrecarga de create_sale');
  assert(sigs[0].sig.includes('timestamp with time zone,uuid'), 'sobrecarga com idempotencia');
});

await test('create_sale rejeita tipo de pagamento inválido', async () => {
  await asUser(db, IDS.sellerMember);
  const items = JSON.stringify([{ product_id: IDS.pOpen, product_name: 'Notebook', quantity: 1, unit_price_cents: 100000 }]);
  await expectError(db,
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb)`,
    [IDS.storeS, null, 'Cliente', null, 'HACK', 'pickup', 0, '', null, 1, items], /invalid payment type/);
});

await test('create_sale valida estoque agregado de linhas duplicadas', async () => {
  await asUser(db, IDS.sellerMember);
  const items = JSON.stringify([
    { product_id: IDS.pOpen, product_name: 'Notebook', quantity: 2, unit_price_cents: 100000 },
    { product_id: IDS.pOpen, product_name: 'Notebook', quantity: 2, unit_price_cents: 100000 },
  ]);
  await expectError(db,
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb)`,
    [IDS.storeS, null, 'Cliente', null, 'CASH', 'pickup', 0, '', null, 1, items], /insufficient stock/);
  await asService(db);
  assertEqual((await one(`select stock_quantity from public.products where id = $1`, [IDS.pOpen])).stock_quantity, 3, 'estoque intacto');
});

await test('create_sale rejeita cliente de outra loja', async () => {
  await asService(db);
  const customer = await one(
    `insert into public.customers (store_id, name) values ($1, 'Cliente B') returning id`,
    [IDS.storeB],
  );
  await asUser(db, IDS.sellerMember);
  const items = JSON.stringify([{ product_id: IDS.pOpen, product_name: 'Notebook', quantity: 1, unit_price_cents: 100000 }]);
  await expectError(db,
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb)`,
    [IDS.storeS, customer.id, 'Cliente', null, 'CASH', 'pickup', 0, '', null, 1, items], /customer not found/);
});

await test('create_sale válido baixa estoque e registra venda/itens/financeiro', async () => {
  await asUser(db, IDS.sellerMember);
  const items = JSON.stringify([{ product_id: IDS.pOpen, product_name: 'Notebook', quantity: 1, unit_price_cents: 100000 }]);
  const res = await one(
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb) as sale`,
    [IDS.storeS, null, 'Cliente', null, 'CASH', 'pickup', 7, 'obs', null, 1, items],
  );
  assertEqual(res.sale.total_cents, 100000, 'total');
  assertEqual(res.sale.cost_cents, 50000, 'custo do servidor');
  await asService(db);
  assertEqual((await one(`select stock_quantity from public.products where id = $1`, [IDS.pOpen])).stock_quantity, 2, 'estoque -1');
  const ft = await one(`select count(*)::int as n from public.financial_transactions where reference_id = $1`, [res.sale.id]);
  assertEqual(ft.n, 1, 'financeiro criado');
  const war = await one(`select count(*)::int as n from public.warranties where sale_id = $1`, [res.sale.id]);
  assertEqual(war.n, 1, 'garantia criada');
});

await test('assinatura vencida bloqueia escrita, create_sale e consume_quota', async () => {
  await asService(db);
  await db.query(
    `update public.subscriptions set current_period_end = now() - interval '1 day' where store_id = $1 and status = 'active'`,
    [IDS.storeS],
  );
  await asUser(db, IDS.sellerMember);
  await expectError(db,
    `insert into public.products (store_id, name, price_cents) values ($1, 'bloqueado', 100)`,
    [IDS.storeS], /row-level security/);
  const items = JSON.stringify([{ product_id: IDS.pOpen, product_name: 'Notebook', quantity: 1, unit_price_cents: 100000 }]);
  await expectError(db,
    `select public.create_sale($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb)`,
    [IDS.storeS, null, 'Cliente', null, 'CASH', 'pickup', 0, '', null, 1, items], /not allowed|subscription inactive/);
  await expectError(db, `select public.consume_quota($1, 'ai_chat', 1)`, [IDS.storeS], /subscription required|not available on current plan/);

  await asService(db);
  await db.query(
    `update public.subscriptions set current_period_end = now() + interval '30 days' where store_id = $1 and status = 'active'`,
    [IDS.storeS],
  );
});

await test('consume_quota respeita limite do plano', async () => {
  await asUser(db, IDS.sellerMember);
  const first = await one(`select public.consume_quota($1, 'ai_chat', 1) as r`, [IDS.storeS]);
  assertEqual(first.r.used, 1, 'usou 1');
  await asService(db);
  await db.query(
    `insert into public.usage_counters (store_id, feature, period_start, used, limit_value)
     values ($1, 'ai_chat', date_trunc('month', now())::date, 30, 30)
     on conflict (store_id, feature, period_start) do update set used = 30`,
    [IDS.storeS],
  );
  await asUser(db, IDS.sellerMember);
  await expectError(db, `select public.consume_quota($1, 'ai_chat', 1)`, [IDS.storeS], /quota exceeded/);
  await asService(db);
  await db.query(`delete from public.usage_counters where store_id = $1 and feature = 'ai_chat'`, [IDS.storeS]);
  await db.query(`delete from public.usage_events where store_id = $1 and feature = 'ai_chat'`, [IDS.storeS]);
});

await test('notificações: membro só atualiza (marcar lida), não insere', async () => {
  await asService(db);
  const notif = await one(
    `insert into public.notifications (store_id, kind, title, body) values ($1, 'SYSTEM', 'Teste', 'corpo') returning id`,
    [IDS.storeS],
  );
  await asUser(db, IDS.sellerMember);
  await expectError(db,
    `insert into public.notifications (store_id, kind, title, body) values ($1, 'SYSTEM', 'fake', 'fake')`,
    [IDS.storeS], /row-level security/);
  const updated = await rows(`update public.notifications set read_at = now() where id = $1 returning id`, [notif.id]);
  assertEqual(updated.length, 1, 'pode marcar como lida');
});

await test('publish_marketplace_listing valida assinatura e termos', async () => {
  await asUser(db, IDS.buyer);
  await db.query(`select public.accept_marketplace_terms()`);
  const published = await one(`select public.publish_marketplace_listing($1, 90000, 'meu iphone') as id`, [IDS.pBuyerOwn]);
  assert(published.id, 'publicou com assinatura ativa');

  await asService(db);
  await db.query(
    `update public.subscriptions set current_period_end = now() - interval '1 day' where store_id = $1 and status = 'active'`,
    [IDS.storeB],
  );
  await asUser(db, IDS.buyer);
  await expectError(db, `select public.publish_marketplace_listing($1, 90000, 'x')`, [IDS.pBuyerOther], /not allowed|not available on current plan/);
  await asService(db);
  await db.query(
    `update public.subscriptions set current_period_end = now() + interval '30 days' where store_id = $1 and status = 'active'`,
    [IDS.storeB],
  );
});

// ---------------------------------------------------------------------------
const failed = results.filter((r) => !r.ok);
console.log(`\n${results.length - failed.length}/${results.length} testes SQL/RLS passaram`);
if (failed.length > 0) {
  console.log('Falhas:');
  for (const item of failed) console.log(` - [${item.group}] ${item.name}: ${item.error}`);
}
await db.close();
process.exit(failed.length > 0 ? 1 : 0);
