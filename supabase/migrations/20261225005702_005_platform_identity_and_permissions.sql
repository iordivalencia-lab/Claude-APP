
BEGIN;

DO $$
DECLARE v_owner_count integer;
BEGIN
  SELECT count(*) INTO v_owner_count
  FROM public.store_members
  WHERE role = 'owner';
  IF v_owner_count <> 1 THEN
    RAISE EXCEPTION 'Bootstrap detenido: se esperaba exactamente un propietario inicial y se encontraron %', v_owner_count;
  END IF;
END;
$$;

CREATE TABLE IF NOT EXISTS public.platform_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('super_admin')),
  created_at timestamptz NOT NULL DEFAULT now(),
  created_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS platform_members_single_super_admin
  ON public.platform_members (role) WHERE role = 'super_admin';

INSERT INTO public.platform_members (user_id, role)
SELECT sm.user_id, 'super_admin'
FROM public.store_members sm
WHERE sm.role = 'owner'
  AND NOT EXISTS (SELECT 1 FROM public.platform_members);

CREATE TABLE IF NOT EXISTS public.permissions (
  permission_key text PRIMARY KEY,
  module_key text NOT NULL,
  description text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT permissions_key_format CHECK (permission_key ~ '^[a-z][a-z0-9_.:-]{2,100}$')
);
CREATE TABLE IF NOT EXISTS public.role_permissions (
  role public.store_member_role NOT NULL,
  permission_key text NOT NULL REFERENCES public.permissions(permission_key) ON DELETE CASCADE,
  allowed boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (role, permission_key)
);
CREATE TABLE IF NOT EXISTS public.store_member_permissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  store_member_id uuid NOT NULL REFERENCES public.store_members(id) ON DELETE CASCADE,
  permission_key text NOT NULL REFERENCES public.permissions(permission_key) ON DELETE CASCADE,
  effect text NOT NULL CHECK (effect IN ('allow', 'deny')),
  granted_by uuid NULL REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (store_member_id, permission_key)
);
CREATE INDEX IF NOT EXISTS store_member_permissions_permission_idx
  ON public.store_member_permissions (permission_key);

CREATE OR REPLACE FUNCTION public.is_platform_admin()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.platform_members pm
    WHERE pm.user_id = (SELECT auth.uid()) AND pm.role = 'super_admin'
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_store_member(p_store_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT public.is_platform_admin() OR EXISTS (
    SELECT 1 FROM public.store_members sm
    WHERE sm.store_id = p_store_id AND sm.user_id = (SELECT auth.uid())
  );
$function$;

CREATE OR REPLACE FUNCTION public.is_store_owner_or_admin(p_store_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT public.is_platform_admin() OR EXISTS (
    SELECT 1 FROM public.store_members sm
    WHERE sm.store_id = p_store_id AND sm.user_id = (SELECT auth.uid())
      AND sm.role IN ('owner', 'admin')
  );
$function$;

CREATE OR REPLACE FUNCTION public.resolve_store_actor_role(p_store_id uuid)
RETURNS public.actor_role LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT COALESCE(
    (SELECT CASE sm.role
       WHEN 'admin' THEN 'admin'::public.actor_role
       WHEN 'owner' THEN 'owner'::public.actor_role
       ELSE 'staff'::public.actor_role
     END
     FROM public.store_members sm
     WHERE sm.user_id = (SELECT auth.uid()) AND sm.store_id = p_store_id
     LIMIT 1),
    CASE WHEN (SELECT auth.uid()) IS NULL THEN 'system'::public.actor_role
         WHEN public.is_platform_admin() THEN 'admin'::public.actor_role
         ELSE 'staff'::public.actor_role END
  );
$function$;

CREATE OR REPLACE FUNCTION public.has_store_permission(p_store_id uuid, p_permission_key text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT CASE
    WHEN public.is_platform_admin() THEN true
    WHEN EXISTS (
      SELECT 1 FROM public.store_members sm
      WHERE sm.store_id = p_store_id AND sm.user_id = (SELECT auth.uid()) AND sm.role = 'owner'
    ) THEN true
    ELSE COALESCE((
      SELECT CASE
        WHEN smp.effect = 'allow' THEN true
        WHEN smp.effect = 'deny' THEN false
        ELSE rp.allowed
      END
      FROM public.store_members sm
      LEFT JOIN public.store_member_permissions smp
        ON smp.store_member_id = sm.id AND smp.permission_key = p_permission_key
      LEFT JOIN public.role_permissions rp
        ON rp.role = sm.role AND rp.permission_key = p_permission_key
      WHERE sm.store_id = p_store_id AND sm.user_id = (SELECT auth.uid())
      LIMIT 1
    ), false)
  END;
$function$;

ALTER TABLE public.platform_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.store_member_permissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS platform_members_super_admin_all ON public.platform_members;
CREATE POLICY platform_members_super_admin_all ON public.platform_members
  FOR ALL TO authenticated USING ((SELECT public.is_platform_admin()))
  WITH CHECK ((SELECT public.is_platform_admin()));

DROP POLICY IF EXISTS permissions_authenticated_read ON public.permissions;
CREATE POLICY permissions_authenticated_read ON public.permissions
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS role_permissions_authenticated_read ON public.role_permissions;
CREATE POLICY role_permissions_authenticated_read ON public.role_permissions
  FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS store_member_permissions_read ON public.store_member_permissions;
CREATE POLICY store_member_permissions_read ON public.store_member_permissions
  FOR SELECT TO authenticated USING (
    public.is_platform_admin()
    OR EXISTS (
      SELECT 1 FROM public.store_members sm
      WHERE sm.id = store_member_permissions.store_member_id
        AND (sm.user_id = (SELECT auth.uid()) OR public.is_store_owner_or_admin(sm.store_id))
    )
  );

GRANT SELECT ON public.permissions, public.role_permissions,
  public.platform_members, public.store_member_permissions TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_platform_admin() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_store_member(uuid) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_store_owner_or_admin(uuid) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_store_actor_role(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_store_permission(uuid, text) TO authenticated;

REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
  ON public.platform_members, public.permissions, public.role_permissions, public.store_member_permissions
  FROM anon, authenticated;

COMMIT;
