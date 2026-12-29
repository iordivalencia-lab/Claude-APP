-- Enforce granular store permissions in operational RLS policies.
-- Public reads remain limited to active catalog/promotion records.
-- Customer-owned records remain visible to their authenticated customer.

DROP POLICY IF EXISTS categories_select ON public.categories;
DROP POLICY IF EXISTS categories_write ON public.categories;
CREATE POLICY categories_public_or_menu_read ON public.categories
  FOR SELECT TO anon, authenticated
  USING (is_active = true OR (auth.uid() IS NOT NULL AND has_store_permission(store_id, 'menu.view')));
CREATE POLICY categories_menu_manage ON public.categories
  FOR ALL TO authenticated
  USING (has_store_permission(store_id, 'menu.manage'))
  WITH CHECK (has_store_permission(store_id, 'menu.manage'));

DROP POLICY IF EXISTS products_select ON public.products;
DROP POLICY IF EXISTS products_write ON public.products;
CREATE POLICY products_public_or_menu_read ON public.products
  FOR SELECT TO anon, authenticated
  USING (is_active = true OR (auth.uid() IS NOT NULL AND has_store_permission(store_id, 'menu.view')));
CREATE POLICY products_menu_manage ON public.products
  FOR ALL TO authenticated
  USING (has_store_permission(store_id, 'menu.manage'))
  WITH CHECK (has_store_permission(store_id, 'menu.manage'));

DROP POLICY IF EXISTS variants_select ON public.product_variants;
DROP POLICY IF EXISTS variants_write ON public.product_variants;
CREATE POLICY variants_public_or_menu_read ON public.product_variants
  FOR SELECT TO anon, authenticated
  USING (is_active = true OR (auth.uid() IS NOT NULL AND has_store_permission(store_id, 'menu.view')));
CREATE POLICY variants_menu_manage ON public.product_variants
  FOR ALL TO authenticated
  USING (has_store_permission(store_id, 'menu.manage'))
  WITH CHECK (has_store_permission(store_id, 'menu.manage'));

DROP POLICY IF EXISTS orders_select ON public.orders;
DROP POLICY IF EXISTS orders_update_member ON public.orders;
CREATE POLICY orders_select_permission_or_customer ON public.orders
  FOR SELECT TO authenticated
  USING (
    has_store_permission(store_id, 'orders.view')
    OR EXISTS (SELECT 1 FROM public.customers c
      WHERE c.id = orders.customer_id AND c.auth_user_id = (SELECT auth.uid()))
  );
CREATE POLICY orders_update_permission ON public.orders
  FOR UPDATE TO authenticated
  USING (has_store_permission(store_id, 'orders.manage'))
  WITH CHECK (has_store_permission(store_id, 'orders.manage'));

DROP POLICY IF EXISTS order_items_select ON public.order_items;
CREATE POLICY order_items_select_permission_or_customer ON public.order_items
  FOR SELECT TO authenticated
  USING (
    EXISTS (SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
      AND (
        has_store_permission(o.store_id, 'orders.view')
        OR EXISTS (SELECT 1 FROM public.customers c
          WHERE c.id = o.customer_id AND c.auth_user_id = (SELECT auth.uid()))
      ))
  );

DROP POLICY IF EXISTS promotions_select ON public.promotions;
DROP POLICY IF EXISTS promotions_write ON public.promotions;
CREATE POLICY promotions_public_or_staff_read ON public.promotions
  FOR SELECT TO anon, authenticated
  USING (is_active = true OR (auth.uid() IS NOT NULL AND has_store_permission(store_id, 'promotions.view')));
CREATE POLICY promotions_manage_permission ON public.promotions
  FOR ALL TO authenticated
  USING (has_store_permission(store_id, 'promotions.manage'))
  WITH CHECK (has_store_permission(store_id, 'promotions.manage'));

DROP POLICY IF EXISTS rewards_select ON public.promotion_rewards;
DROP POLICY IF EXISTS rewards_write_staff ON public.promotion_rewards;
CREATE POLICY rewards_select_permission_or_customer ON public.promotion_rewards
  FOR SELECT TO authenticated
  USING (
    has_store_permission(store_id, 'loyalty.view')
    OR EXISTS (SELECT 1 FROM public.customers c
      WHERE c.id = promotion_rewards.customer_id AND c.auth_user_id = (SELECT auth.uid()))
  );

DROP POLICY IF EXISTS punch_cards_select ON public.punch_cards;
DROP POLICY IF EXISTS punch_cards_write_staff ON public.punch_cards;
CREATE POLICY punch_cards_select_permission_or_customer ON public.punch_cards
  FOR SELECT TO authenticated
  USING (
    has_store_permission(store_id, 'loyalty.view')
    OR EXISTS (SELECT 1 FROM public.customers c
      WHERE c.id = punch_cards.customer_id AND c.auth_user_id = (SELECT auth.uid()))
  );

DROP POLICY IF EXISTS loyalty_ledger_select ON public.loyalty_ledger;
CREATE POLICY loyalty_ledger_select_permission_or_customer ON public.loyalty_ledger
  FOR SELECT TO authenticated
  USING (
    has_store_permission(store_id, 'loyalty.view')
    OR EXISTS (SELECT 1 FROM public.customers c
      WHERE c.id = loyalty_ledger.customer_id AND c.auth_user_id = (SELECT auth.uid()))
  );

DROP POLICY IF EXISTS audit_logs_select ON public.audit_logs;
CREATE POLICY audit_logs_select_permission ON public.audit_logs
  FOR SELECT TO authenticated
  USING (store_id IS NOT NULL AND has_store_permission(store_id, 'reports.view'));

DROP POLICY IF EXISTS guards_member_only ON public.customer_phone_guards;
CREATE POLICY guards_orders_manage ON public.customer_phone_guards
  FOR ALL TO authenticated
  USING (store_id IS NOT NULL AND has_store_permission(store_id, 'orders.manage'))
  WITH CHECK (store_id IS NOT NULL AND has_store_permission(store_id, 'orders.manage'));

DROP POLICY IF EXISTS stores_update_owner_admin ON public.stores;
CREATE POLICY stores_update_settings_permission ON public.stores
  FOR UPDATE TO authenticated
  USING (has_store_permission(id, 'settings.manage'))
  WITH CHECK (has_store_permission(id, 'settings.manage'));