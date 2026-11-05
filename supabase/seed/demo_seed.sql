-- Seed opcional de demonstração.
-- Use somente em desenvolvimento/homologação. Não execute em produção com dados reais.
-- Requer uma loja já criada (faça login uma vez no app para o bootstrap criar a loja).
--
-- Como executar:
--   1. Abra o SQL Editor do Supabase.
--   2. Cole este arquivo e execute.
--   3. Recarregue o app.
--
-- O script é idempotente por loja: se a loja já tiver produtos, ele não duplica.

do $$
declare
  v_store uuid;
  v_search uuid;
begin
  select id into v_store
  from public.stores
  where deleted_at is null
  order by created_at
  limit 1;

  if v_store is null then
    raise notice 'Nenhuma loja encontrada. Faça login no app primeiro.';
    return;
  end if;

  if exists (select 1 from public.products where store_id = v_store and deleted_at is null) then
    raise notice 'A loja % já possui produtos. Seed ignorado.', v_store;
    return;
  end if;

  insert into public.products (
    store_id, name, description, category, image_url, condition,
    cost_cents, price_cents, stock_quantity, min_stock, status, brand, model
  ) values
    (v_store, 'iPhone 15 Pro de 128Gb', 'Aparelho revisado, bateria saudável.', 'iPhone',
     'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=600&q=80', 'Usado',
     295000, 340000, 0, 1, 'AVAILABLE', 'Apple', 'iPhone 15 Pro'),
    (v_store, 'iPhone 13 Rose de 128Gb', 'Procedência conferida e IMEI validado.', 'iPhone',
     'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=600&q=80', 'Usado',
     80000, 150000, 0, 1, 'AVAILABLE', 'Apple', 'iPhone 13'),
    (v_store, 'iPhone 15 Pro Max 256Gb', 'Carcaça impecável, com garantia.', 'iPhone',
     'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=600&q=80', 'Usado',
     335000, 385000, 0, 1, 'AVAILABLE', 'Apple', 'iPhone 15 Pro Max'),
    (v_store, 'iPhone 13 de 128Gb', 'Aparelho pronto para uso.', 'iPhone',
     'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=600&q=80', 'Usado',
     175000, 215000, 1, 0, 'AVAILABLE', 'Apple', 'iPhone 13'),
    (v_store, 'iPhone 15 de 128Gb', 'Bateria acima de 90%.', 'iPhone',
     'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=600&q=80', 'Usado',
     230000, 270000, 0, 1, 'AVAILABLE', 'Apple', 'iPhone 15'),
    (v_store, 'iPhone 13 Pro Max de 128Gb', 'Tela original, Face ID funcionando.', 'iPhone',
     'https://images.unsplash.com/photo-1632661674596-df8be070a5c5?w=600&q=80', 'Usado',
     225000, 270000, 0, 1, 'AVAILABLE', 'Apple', 'iPhone 13 Pro Max'),
    (v_store, 'iPhone 16 de 128Gb', 'Lacrado, com nota fiscal.', 'iPhone',
     'https://images.unsplash.com/photo-1695048133142-1a20484d2569?w=600&q=80', 'Novo',
     310000, 370000, 1, 0, 'AVAILABLE', 'Apple', 'iPhone 16'),
    (v_store, 'iPhone 11 de 64Gb', 'Ótimo custo-benefício.', 'iPhone',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80', 'Usado',
     70000, 110000, 2, 0, 'AVAILABLE', 'Apple', 'iPhone 11');

  insert into public.radar_searches (
    store_id, name, description, term, source, min_price_cents, max_price_cents,
    state, city, frequency_minutes, active, mode
  ) values (
    v_store, 'iPhone 11', 'Busca de demonstração para validar o radar.',
    'iPhone 11', 'FACEBOOK', 0, 120000, 'RJ', 'Rio de Janeiro', 30, true, 'AUTOMATIC'
  ) returning id into v_search;

  insert into public.opportunities (
    search_id, store_id, source, external_id, title, description,
    price_cents, average_price_cents, location, url, image_url, found_at, status
  ) values
    (v_search, v_store, 'FACEBOOK', 'demo-fb-1', 'iPhone 11 64GB',
     'Oportunidade de demonstração.', 55000, 71995, 'Rio de Janeiro, RJ',
     'https://facebook.com/marketplace',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
     now() - interval '6 hours', 'NEW'),
    (v_search, v_store, 'FACEBOOK', 'demo-fb-2', 'iPhone 11',
     'Oportunidade de demonstração.', 23000, 71995, 'Nilópolis, RJ',
     'https://facebook.com/marketplace',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
     now() - interval '1 day', 'NEW'),
    (v_search, v_store, 'FACEBOOK', 'demo-fb-3', 'iPhone 11 64GB Face ID off',
     'Oportunidade de demonstração.', 60000, 71995, 'Rio de Janeiro, RJ',
     'https://facebook.com/marketplace',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
     now() - interval '6 hours', 'NEW'),
    (v_search, v_store, 'FACEBOOK', 'demo-fb-4', 'iPhone 11',
     'Oportunidade de demonstração.', 40000, 71995, 'Rio de Janeiro, RJ',
     'https://facebook.com/marketplace',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
     now() - interval '22 hours', 'NEW'),
    (v_search, v_store, 'OLX', 'demo-olx-1', 'iPhone 11 64GB',
     'Oportunidade de demonstração.', 80000, 71995, 'Niterói, RJ',
     'https://olx.com.br',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
     now() - interval '3 hours', 'NEW'),
    (v_search, v_store, 'ENJOEI', 'demo-enjoei-1', 'iPhone 11 64GB',
     'Oportunidade de demonstração.', 70000, 71995, 'São Paulo, SP',
     'https://enjoei.com.br',
     'https://images.unsplash.com/photo-1592750475338-74b7b21085ab?w=600&q=80',
     now() - interval '8 hours', 'NEW');

  insert into public.notifications (store_id, kind, title, body, action_url)
  values (
    v_store, 'OPPORTUNITY', 'Radar de demonstração ativo',
    'Foram adicionadas 6 oportunidades de exemplo para você testar.',
    '/monitoramento/melhores-oportunidades'
  );

  raise notice 'Seed de demonstração aplicado na loja %.', v_store;
end $$;
