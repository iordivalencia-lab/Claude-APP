-- Team administration helper: evaluates the explicit team.manage permission
-- without relying on a policy that recursively queries store_member_permissions.
CREATE OR REPLACE FUNCTION public.can_manage_store_team(p_store_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT COALESCE(
    public.is_platform_admin()
    OR public.has_store_permission(p_store_id, 'team.manage'),
    false
  );
$function$;

REVOKE ALL ON FUNCTION public.can_manage_store_team(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_manage_store_team(uuid) TO authenticated;

-- Customer records are global; staff access is scoped through orders in their store.
DROP POLICY IF EXISTS customers_select_self_or_admin ON public.customers;
CREATE POLICY customers_select_self_or_authorized_store ON public.customers
FOR SELECT TO authenticated
USING (
  auth_user_id = (SELECT auth.uid())
  OR is_platform_admin()
  OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.customer_id = customers.id
      AND has_store_permission(o.store_id, 'customers.view')
  )
);

DROP POLICY IF EXISTS customers_update_self_or_admin ON public.customers;
CREATE POLICY customers_update_self_or_customer_manager ON public.customers
FOR UPDATE TO authenticated
USING (
  auth_user_id = (SELECT auth.uid())
  OR is_platform_admin()
  OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.customer_id = customers.id
      AND has_store_permission(o.store_id, 'customers.manage')
  )
)
WITH CHECK (
  auth_user_id = (SELECT auth.uid())
  OR is_platform_admin()
  OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.customer_id = customers.id
      AND has_store_permission(o.store_id, 'customers.manage')
  )
);

-- Promotion redemption history: customer-owned access or staff promotion access.
DROP POLICY IF EXISTS redemptions_select ON public.promotion_redemptions;
CREATE POLICY redemptions_select_permission_or_customer ON public.promotion_redemptions
FOR SELECT TO authenticated
USING (
  has_store_permission(store_id, 'promotions.view')
  OR EXISTS (
    SELECT 1 FROM public.customers c
    WHERE c.id = promotion_redemptions.customer_id
      AND c.auth_user_id = (SELECT auth.uid())
  )
);

-- Team roster: self-read, authorized team read, and explicit team.manage for writes.
DROP POLICY IF EXISTS store_members_manage_admin ON public.store_members;
CREATE POLICY store_members_manage_permission ON public.store_members
FOR ALL TO authenticated
USING (can_manage_store_team(store_id))
WITH CHECK (can_manage_store_team(store_id));

DROP POLICY IF EXISTS store_members_select ON public.store_members;
CREATE POLICY store_members_select_permission_or_self ON public.store_members
FOR SELECT TO authenticated
USING (
  user_id = (SELECT auth.uid())
  OR has_store_permission(store_id, 'team.view')
);

-- Individual permission overrides are visible to the member and manageable only
-- by a user with team.manage for the associated store.
DROP POLICY IF EXISTS store_member_permissions_read ON public.store_member_permissions;
CREATE POLICY store_member_permissions_read ON public.store_member_permissions
FOR SELECT TO authenticated
USING (
  is_platform_admin()
  OR EXISTS (
    SELECT 1 FROM public.store_members sm
    WHERE sm.id = store_member_permissions.store_member_id
      AND (
        sm.user_id = (SELECT auth.uid())
        OR has_store_permission(sm.store_id, 'team.view')
      )
  )
);

CREATE POLICY store_member_permissions_manage ON public.store_member_permissions
FOR ALL TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.store_members sm
    WHERE sm.id = store_member_permissions.store_member_id
      AND can_manage_store_team(sm.store_id)
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.store_members sm
    WHERE sm.id = store_member_permissions.store_member_id
      AND can_manage_store_team(sm.store_id)
  )
);