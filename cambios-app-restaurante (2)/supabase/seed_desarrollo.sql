-- SOLO BASE DE DESARROLLO. Ejecutar DESPUÉS de la migración 004 y ANTES de la 005,
-- que exige exactamente un propietario. Antes: crea un usuario en Authentication.
do $$
declare v_user uuid; v_store uuid;
begin
  if exists (select 1 from public.stores) then
    raise exception 'La base ya tiene negocios: este archivo es solo para una base vacía';
  end if;
  select id into v_user from auth.users order by created_at limit 1;
  if v_user is null then raise exception 'Primero crea un usuario en Authentication'; end if;
  insert into public.stores (slug, name) values ('negocio-prueba', 'Negocio de prueba (demo)')
    returning id into v_store;
  insert into public.store_members (store_id, user_id, role) values (v_store, v_user, 'owner');
end $$;
