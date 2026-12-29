
BEGIN;

INSERT INTO public.permissions (permission_key, module_key, description) VALUES
('dashboard.view','dashboard','Consultar el panel del negocio'),
('orders.view','orders','Consultar pedidos y su detalle'),
('orders.manage','orders','Confirmar, actualizar y cancelar pedidos'),
('kitchen.view','kitchen','Consultar la cola de cocina'),
('kitchen.manage','kitchen','Actualizar preparación y estado de cocina'),
('menu.view','menu','Consultar el menú digital'),
('menu.manage','menu','Crear y modificar categorías, productos y variantes'),
('customers.view','customers','Consultar clientes del negocio'),
('customers.manage','customers','Administrar información de clientes'),
('loyalty.view','loyalty','Consultar tarjetas, recompensas y movimientos'),
('loyalty.manage','loyalty','Administrar sellos y recompensas'),
('promotions.view','promotions','Consultar promociones y cupones'),
('promotions.manage','promotions','Crear y modificar promociones y cupones'),
('reports.view','reports','Consultar ventas e informes'),
('settings.view','settings','Consultar configuración del negocio'),
('settings.manage','settings','Modificar configuración del negocio'),
('team.view','team','Consultar integrantes del negocio'),
('team.manage','team','Administrar integrantes y sus permisos')
ON CONFLICT (permission_key) DO UPDATE
SET module_key = EXCLUDED.module_key,
    description = EXCLUDED.description;

-- Owner remains full-access through has_store_permission().
-- Admin baseline: all operational capabilities, but team permissions remain owner-controlled.
INSERT INTO public.role_permissions (role, permission_key, allowed)
SELECT 'admin'::public.store_member_role, p.permission_key, true
FROM public.permissions p
WHERE p.permission_key <> 'team.manage'
ON CONFLICT (role, permission_key) DO UPDATE SET allowed = EXCLUDED.allowed;

-- Staff baseline is intentionally limited to day-to-day work.
INSERT INTO public.role_permissions (role, permission_key, allowed)
SELECT 'staff'::public.store_member_role, p.permission_key, true
FROM public.permissions p
WHERE p.permission_key IN (
  'dashboard.view','orders.view','orders.manage',
  'kitchen.view','kitchen.manage','menu.view',
  'customers.view','loyalty.view','promotions.view','reports.view'
)
ON CONFLICT (role, permission_key) DO UPDATE SET allowed = EXCLUDED.allowed;

-- Remove broad anonymous table privileges. Public browsing remains SELECT-only.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
GRANT SELECT ON public.stores, public.categories, public.products,
  public.product_variants, public.promotions TO anon;

-- Authenticated clients do not need schema-level administrative table privileges.
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public
  FROM authenticated;

-- New authorization tables are never anonymously readable.
REVOKE ALL PRIVILEGES ON public.platform_members, public.permissions,
  public.role_permissions, public.store_member_permissions FROM anon;
GRANT SELECT ON public.permissions, public.role_permissions,
  public.platform_members, public.store_member_permissions TO authenticated;

-- Secret material must never be accessible from browser roles.
REVOKE ALL PRIVILEGES ON public.store_secrets FROM anon, authenticated;

COMMIT;
