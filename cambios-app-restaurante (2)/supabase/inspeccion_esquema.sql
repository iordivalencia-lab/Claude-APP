-- SOLO LECTURA. Pegar en Supabase > SQL Editor. No lee filas de tus tablas
-- de negocio: solo devuelve la estructura, en una celda JSON.
select jsonb_pretty(jsonb_build_object(
  'columnas', (select jsonb_agg(to_jsonb(c) order by c.table_name, c.ordinal_position)
    from (select table_name, ordinal_position, column_name, data_type, udt_name, is_nullable, column_default
          from information_schema.columns where table_schema = 'public') c),
  'restricciones', (select jsonb_agg(jsonb_build_object('tabla', conrelid::regclass::text,
      'nombre', conname, 'def', pg_get_constraintdef(oid)) order by conrelid::regclass::text, conname)
    from pg_constraint where connamespace = 'public'::regnamespace and conrelid <> 0),
  'indices', (select jsonb_agg(indexdef order by tablename, indexname)
    from pg_indexes where schemaname = 'public'),
  'rls', (select jsonb_agg(jsonb_build_object('tabla', relname, 'activo', relrowsecurity,
      'forzado', relforcerowsecurity) order by relname)
    from pg_class where relnamespace = 'public'::regnamespace and relkind in ('r','p')),
  'politicas', (select jsonb_agg(to_jsonb(p) order by p.tablename, p.policyname)
    from pg_policies p where p.schemaname = 'public'),
  'funciones', (select jsonb_agg(jsonb_build_object('nombre', p.proname,
      'def', pg_get_functiondef(p.oid), 'permisos', p.proacl::text) order by p.proname)
    from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prokind in ('f','p')),
  'disparadores', (select jsonb_agg(pg_get_triggerdef(t.oid) order by t.tgname)
    from pg_trigger t join pg_class r on r.oid = t.tgrelid
    where r.relnamespace = 'public'::regnamespace and not t.tgisinternal),
  'permisos_tablas', (select jsonb_agg(jsonb_build_object('tabla', relname, 'acl', relacl::text) order by relname)
    from pg_class where relnamespace = 'public'::regnamespace and relkind in ('r','p','v','m')),
  'permisos_columnas', (select jsonb_agg(jsonb_build_object('tabla', c.relname, 'columna', a.attname, 'acl', a.attacl::text))
    from pg_attribute a join pg_class c on c.oid = a.attrelid
    where c.relnamespace = 'public'::regnamespace and a.attacl is not null),
  'vistas', (select jsonb_agg(to_jsonb(v)) from pg_views v where v.schemaname = 'public'),
  'tipos_enum', (select jsonb_agg(jsonb_build_object('tipo', t.typname, 'valor', e.enumlabel) order by t.typname, e.enumsortorder)
    from pg_enum e join pg_type t on t.oid = e.enumtypid where t.typnamespace = 'public'::regnamespace)
)) as esquema;
