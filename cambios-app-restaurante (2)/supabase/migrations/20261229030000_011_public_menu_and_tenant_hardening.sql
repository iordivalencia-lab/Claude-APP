-- 011: lectura pública del menú, integridad entre negocios y protección del equipo.
begin;

-- 1. El público lee sin llamar funciones que anon no puede ejecutar.
drop policy if exists categories_public_or_menu_read on public.categories;
create policy categories_public_read on public.categories
  for select to anon, authenticated using (is_active);
create policy categories_team_read on public.categories
  for select to authenticated using (public.has_store_permission(store_id, 'menu.view'));

drop policy if exists products_public_or_menu_read on public.products;
create policy products_public_read on public.products
  for select to anon, authenticated using (is_active);
create policy products_team_read on public.products
  for select to authenticated using (public.has_store_permission(store_id, 'menu.view'));

drop policy if exists variants_public_or_menu_read on public.product_variants;
create policy variants_public_read on public.product_variants
  for select to anon, authenticated using (is_active);
create policy variants_team_read on public.product_variants
  for select to authenticated using (public.has_store_permission(store_id, 'menu.view'));

drop policy if exists promotions_public_or_staff_read on public.promotions;
create policy promotions_public_read on public.promotions
  for select to anon, authenticated using (is_active);
create policy promotions_team_read on public.promotions
  for select to authenticated using (public.has_store_permission(store_id, 'promotions.view'));

-- 2. Una variante o categoría solo puede pertenecer al mismo negocio del producto.
alter table public.products add constraint products_id_store_key unique (id, store_id);
alter table public.categories add constraint categories_id_store_key unique (id, store_id);
alter table public.product_variants add constraint product_variants_same_store_fk
  foreign key (product_id, store_id) references public.products (id, store_id) on delete cascade;
alter table public.products add constraint products_category_same_store_fk
  foreign key (category_id, store_id) references public.categories (id, store_id)
  on delete set null (category_id);

-- 3. Quien no es propietario solo administra personal (staff), nunca a sí mismo,
--    y no puede otorgar permisos que no tiene.
create or replace function public.is_store_owner(p_store_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.store_members
    where store_id = p_store_id and user_id = (select auth.uid()) and role = 'owner');
$$;

create or replace function public.guard_store_members()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  r public.store_members;
begin
  -- Sin sesión de usuario: tareas del servidor o del editor SQL.
  if (select auth.uid()) is null or public.is_platform_admin() then
    return coalesce(new, old);
  end if;
  foreach r in array case tg_op
      when 'INSERT' then array[new] when 'DELETE' then array[old] else array[old, new] end
  loop
    if r.user_id = (select auth.uid()) then
      raise exception 'No puedes modificar tu propia membresía' using errcode = '42501';
    end if;
    if not public.is_store_owner(r.store_id) and r.role <> 'staff' then
      raise exception 'Solo el propietario administra propietarios y administradores' using errcode = '42501';
    end if;
  end loop;
  return coalesce(new, old);
end $$;

create or replace function public.guard_member_permissions()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  r public.store_member_permissions;
  m public.store_members;
begin
  if (select auth.uid()) is null or public.is_platform_admin() then
    return coalesce(new, old);
  end if;
  foreach r in array case tg_op
      when 'INSERT' then array[new] when 'DELETE' then array[old] else array[old, new] end
  loop
    select * into m from public.store_members where id = r.store_member_id;
    continue when not found; -- borrado en cascada de la membresía
    if m.user_id = (select auth.uid()) then
      raise exception 'No puedes modificar tus propios permisos' using errcode = '42501';
    end if;
    if not public.is_store_owner(m.store_id) and (
         m.role <> 'staff' or not public.has_store_permission(m.store_id, r.permission_key)) then
      raise exception 'No puedes delegar ese permiso' using errcode = '42501';
    end if;
  end loop;
  return coalesce(new, old);
end $$;

revoke all on function public.is_store_owner(uuid) from public, anon, authenticated;
revoke all on function public.guard_store_members() from public, anon, authenticated;
revoke all on function public.guard_member_permissions() from public, anon, authenticated;

create trigger trg_guard_store_members before insert or update or delete
  on public.store_members for each row execute function public.guard_store_members();
create trigger trg_guard_member_permissions before insert or update or delete
  on public.store_member_permissions for each row execute function public.guard_member_permissions();

commit;
