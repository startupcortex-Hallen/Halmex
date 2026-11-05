-- Import an opportunity as a product (authorized/manual flow).
create or replace function public.import_opportunity_as_product(
  p_opportunity_id uuid,
  p_cost_cents integer default 0,
  p_price_cents integer default 0
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_opportunity public.opportunities;
  v_product_id uuid;
begin
  select * into v_opportunity
  from public.opportunities
  where id = p_opportunity_id;

  if not found then raise exception 'opportunity not found'; end if;
  if not public.has_store_role(v_opportunity.store_id, array['owner','manager','seller'])
     and not public.is_platform_admin() then
    raise exception 'not allowed';
  end if;

  insert into public.products (
    store_id, name, description, image_url, cost_cents, price_cents,
    stock_quantity, status, condition
  ) values (
    v_opportunity.store_id,
    v_opportunity.title,
    v_opportunity.description,
    v_opportunity.image_url,
    greatest(coalesce(p_cost_cents, 0), 0),
    greatest(coalesce(nullif(p_price_cents, 0), v_opportunity.price_cents), 0),
    1,
    'AVAILABLE',
    'Usado'
  ) returning id into v_product_id;

  update public.opportunities
  set status = 'SAVED'
  where id = p_opportunity_id;

  return v_product_id;
end;
$$;
