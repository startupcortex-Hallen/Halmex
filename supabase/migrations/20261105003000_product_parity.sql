-- Product parity: extra costs, location, category-specific fields and gallery.
alter table public.products
  add column if not exists location text,
  add column if not exists expenses jsonb not null default '[]'::jsonb,
  add column if not exists image_urls jsonb not null default '[]'::jsonb,
  add column if not exists internal_notes text not null default '',
  add column if not exists storage text,
  add column if not exists ram text,
  add column if not exists battery_health text,
  add column if not exists dual_sim boolean;

-- Keep the denormalized total in sync when extra costs are saved.
create or replace function public.set_product_extra_cost()
returns trigger
language plpgsql
as $$
declare
  v_total integer := 0;
  v_item jsonb;
begin
  if new.expenses is not null then
    for v_item in select * from jsonb_array_elements(new.expenses)
    loop
      v_total := v_total + greatest(coalesce((v_item->>'amount_cents')::integer, 0), 0);
    end loop;
  end if;
  new.extra_cost_cents := greatest(coalesce(new.extra_cost_cents, v_total), 0);
  return new;
end;
$$;

drop trigger if exists set_product_extra_cost on public.products;
create trigger set_product_extra_cost
  before insert or update of expenses, extra_cost_cents on public.products
  for each row execute function public.set_product_extra_cost();
