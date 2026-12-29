-- SOLO LECTURA. Historial de migraciones registrado por Supabase, con su SQL.
select jsonb_pretty(jsonb_agg(to_jsonb(m) order by m.version)) as migraciones
from supabase_migrations.schema_migrations m;
