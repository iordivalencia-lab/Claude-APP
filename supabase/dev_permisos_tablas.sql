-- SOLO BASE DE DESARROLLO nueva. Los proyectos recientes de Supabase no dan permisos
-- automáticos sobre las tablas; ejecutar después de las migraciones.
grant select, insert, update, delete on all tables in schema public to authenticated;
grant all on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to authenticated, service_role;
revoke insert, update, delete on public.platform_members, public.permissions,
  public.role_permissions, public.store_member_permissions from authenticated;
revoke all on public.store_secrets from anon, authenticated;
