-- ============================================================================
-- 001_schema.sql (CORREGIDO)
-- Plataforma multi-restaurante (PWA) - San Agustín Loxicha
-- Supabase / PostgreSQL
-- ============================================================================

BEGIN;

-- Extensiones necesarias
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. ENUMS Y TRIGGER GENÉRICO DE updated_at
-- ----------------------------------------------------------------------------

CREATE TYPE public.store_member_role AS ENUM ('owner', 'staff', 'admin');
CREATE TYPE public.delivery_mode AS ENUM ('pickup', 'delivery');
CREATE TYPE public.payment_method AS ENUM ('cash', 'transfer', 'card_on_delivery', 'payment_link');
CREATE TYPE public.payment_status AS ENUM ('pending_collection', 'proof_submitted', 'paid', 'waived');

CREATE TYPE public.order_status AS ENUM (
  'pendiente',
  'confirmado',
  'listo',
  'completado',
  'cancelado',
  'expirado'
);

CREATE TYPE public.pos_status AS ENUM (
  'not_sent',
  'skipped',
  'queued',
  'sending',
  'sent',
  'retry_scheduled',
  'failed_manual'
);

CREATE TYPE public.guard_level AS ENUM ('green', 'yellow', 'red');
CREATE TYPE public.promotion_type AS ENUM ('punch_card', 'coupon', 'combo');
CREATE TYPE public.punch_card_status AS ENUM ('active', 'completed', 'expired', 'frozen');
CREATE TYPE public.reward_status AS ENUM ('available', 'reserved', 'redeemed', 'expired', 'revoked');
CREATE TYPE public.loyalty_reason AS ENUM (
  'order_completed',
  'pos_stamp',
  'redeemed',
  'reversal_cancel',
  'admin_adjustment'
);
CREATE TYPE public.actor_role AS ENUM ('anon', 'customer', 'staff', 'owner', 'admin', 'system');

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. MÓDULO 6: TIENDAS, MEMBRESÍAS Y SECRETOS AISLADOS
-- ----------------------------------------------------------------------------

CREATE TABLE public.stores (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT,
  phone TEXT,
  whatsapp_number TEXT,
  logo_url TEXT,
  banner_url TEXT,
  accent_color TEXT NOT NULL DEFAULT '#1F2937',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  is_open BOOLEAN NOT NULL DEFAULT FALSE,
  estimated_prep_minutes SMALLINT NOT NULL DEFAULT 25 CHECK (estimated_prep_minutes > 0),
  payment_config JSONB NOT NULL DEFAULT jsonb_build_object(
    'cash_enabled', TRUE,
    'transfer_enabled', FALSE,
    'transfer_details', NULL,
    'card_on_delivery_enabled', FALSE,
    'payment_link_enabled', FALSE
  ),
  loyalty_card_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  pos_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  pos_provider TEXT CHECK (pos_provider IS NULL OR pos_provider IN ('loyverse')),
  pos_default_payment_type_id TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT stores_slug_format CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  CONSTRAINT stores_pos_consistency CHECK (
    (pos_enabled = FALSE) OR (pos_provider IS NOT NULL)
  )
);

CREATE TABLE public.store_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.store_member_role NOT NULL DEFAULT 'staff',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT store_members_unique UNIQUE (store_id, user_id)
);

-- Credenciales cifradas en reposo: JAMÁS accesibles desde anon/authenticated vía RLS
CREATE TABLE public.store_secrets (
  store_id UUID PRIMARY KEY REFERENCES public.stores(id) ON DELETE CASCADE,
  loyverse_token_encrypted TEXT NOT NULL,
  key_version SMALLINT NOT NULL DEFAULT 1 CHECK (key_version > 0),
  rotated_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 3. MÓDULOS 1 Y 2: CATÁLOGO, VARIANTES Y DISPONIBILIDAD EN VIVO
-- ----------------------------------------------------------------------------

CREATE TABLE public.categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT categories_name_per_store UNIQUE (store_id, name)
);

CREATE TABLE public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  description TEXT,
  image_url TEXT,
  is_available BOOLEAN NOT NULL DEFAULT TRUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.product_variants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  price_cents INTEGER NOT NULL CHECK (price_cents >= 0),
  loyverse_item_id TEXT,
  loyverse_variant_id TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 4. MÓDULO 8: CLIENTES OPCIONALES, FIDELIZACIÓN Y PROMOCIONES EXTENSIBLES
-- ----------------------------------------------------------------------------

CREATE TABLE public.customers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  auth_user_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,
  full_name TEXT,
  phone_normalized TEXT NOT NULL,
  phone_verified_at TIMESTAMPTZ,
  marketing_opt_in BOOLEAN NOT NULL DEFAULT FALSE,
  marketing_opt_in_at TIMESTAMPTZ,
  opt_in_channel TEXT CHECK (opt_in_channel IS NULL OR opt_in_channel IN ('whatsapp', 'push', 'email')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT customers_phone_10_digits CHECK (phone_normalized ~ '^[0-9]{10}$')
);

CREATE TABLE public.promotions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  type public.promotion_type NOT NULL,
  code TEXT,
  name TEXT NOT NULL,
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  stackable BOOLEAN NOT NULL DEFAULT FALSE,
  priority INTEGER NOT NULL DEFAULT 100,
  starts_at TIMESTAMPTZ,
  ends_at TIMESTAMPTZ,
  rules JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT promotions_date_window CHECK (ends_at IS NULL OR starts_at IS NULL OR ends_at >= starts_at)
);

CREATE UNIQUE INDEX uq_promotions_store_code_upper
  ON public.promotions (store_id, UPPER(code))
  WHERE code IS NOT NULL AND btrim(code) <> '';

CREATE TABLE public.punch_cards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  promotion_id UUID NOT NULL REFERENCES public.promotions(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.customers(id) ON DELETE CASCADE,
  stamps_count INTEGER NOT NULL DEFAULT 0 CHECK (stamps_count >= 0),
  target_stamps INTEGER NOT NULL CHECK (target_stamps > 0),
  status public.punch_card_status NOT NULL DEFAULT 'active',
  last_stamp_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT punch_cards_unique_active_cycle UNIQUE (store_id, promotion_id, customer_id)
);

CREATE TABLE public.promotion_rewards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  promotion_id UUID NOT NULL REFERENCES public.promotions(id) ON DELETE RESTRICT,
  customer_id UUID NOT NULL REFERENCES public.customers(id) ON DELETE CASCADE,
  source_punch_card_id UUID REFERENCES public.punch_cards(id) ON DELETE SET NULL,
  status public.reward_status NOT NULL DEFAULT 'available',
  reserved_by_order_id UUID,
  expires_at TIMESTAMPTZ,
  redeemed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 5. MÓDULO 3: ANTI-SPAM (customer_phone_guards), PEDIDOS Y DETALLE
-- ----------------------------------------------------------------------------

CREATE TABLE public.customer_phone_guards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  phone_normalized TEXT NOT NULL,
  store_id UUID REFERENCES public.stores(id) ON DELETE CASCADE,
  risk_level public.guard_level NOT NULL DEFAULT 'green',
  recent_orders_count INTEGER NOT NULL DEFAULT 0 CHECK (recent_orders_count >= 0),
  completed_orders_count INTEGER NOT NULL DEFAULT 0 CHECK (completed_orders_count >= 0),
  cancel_count INTEGER NOT NULL DEFAULT 0 CHECK (cancel_count >= 0),
  blocked_until TIMESTAMPTZ,
  last_order_at TIMESTAMPTZ,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT guards_phone_10_digits CHECK (phone_normalized ~ '^[0-9]{10}$')
);

CREATE UNIQUE INDEX uq_phone_guards_global_or_store
  ON public.customer_phone_guards (phone_normalized, COALESCE(store_id, '00000000-0000-0000-0000-000000000000'::uuid));

CREATE TABLE public.orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE RESTRICT,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  tracking_token UUID NOT NULL DEFAULT gen_random_uuid() UNIQUE,
  order_number INTEGER NOT NULL CHECK (order_number > 0),
  order_date DATE NOT NULL DEFAULT CURRENT_DATE,

  customer_name TEXT NOT NULL CHECK (char_length(btrim(customer_name)) >= 2),
  customer_phone TEXT NOT NULL CHECK (customer_phone ~ '^[0-9]{10}$'),
  delivery_mode public.delivery_mode NOT NULL DEFAULT 'pickup',
  delivery_address TEXT,
  notes TEXT,

  payment_method public.payment_method NOT NULL,
  payment_status public.payment_status NOT NULL DEFAULT 'pending_collection',
  cash_tendered_cents INTEGER CHECK (cash_tendered_cents IS NULL OR cash_tendered_cents >= 0),

  subtotal_cents INTEGER NOT NULL CHECK (subtotal_cents >= 0),
  discount_cents INTEGER NOT NULL DEFAULT 0 CHECK (discount_cents >= 0),
  total_cents INTEGER NOT NULL CHECK (total_cents >= 0),
  promo_summary_snapshot JSONB,

  status public.order_status NOT NULL DEFAULT 'pendiente',
  cancel_reason TEXT,
  requires_phone_verification BOOLEAN NOT NULL DEFAULT FALSE,

  pos_status public.pos_status NOT NULL DEFAULT 'not_sent',
  pos_idempotency_key TEXT UNIQUE,
  pos_receipt_id TEXT,
  pos_attempts INTEGER NOT NULL DEFAULT 0 CHECK (pos_attempts >= 0),
  pos_next_retry_at TIMESTAMPTZ,
  pos_last_error TEXT,

  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  confirmed_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  cancelled_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

  CONSTRAINT orders_discount_le_subtotal CHECK (discount_cents <= subtotal_cents),
  CONSTRAINT orders_total_matches CHECK (total_cents = subtotal_cents - discount_cents),
  CONSTRAINT orders_folio_per_store_day UNIQUE (store_id, order_date, order_number)
);

ALTER TABLE public.promotion_rewards
  ADD CONSTRAINT fk_rewards_reserved_order
  FOREIGN KEY (reserved_by_order_id) REFERENCES public.orders(id) ON DELETE SET NULL;

CREATE TABLE public.order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE RESTRICT,
  product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
  variant_id UUID REFERENCES public.product_variants(id) ON DELETE SET NULL,
  product_name_snapshot TEXT NOT NULL,
  variant_name_snapshot TEXT NOT NULL,
  unit_price_cents_snapshot INTEGER NOT NULL CHECK (unit_price_cents_snapshot >= 0),
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  line_notes TEXT,
  is_combo_component BOOLEAN NOT NULL DEFAULT FALSE,
  combo_group_id UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.promotion_redemptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  promotion_id UUID NOT NULL REFERENCES public.promotions(id) ON DELETE RESTRICT,
  order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  customer_id UUID REFERENCES public.customers(id) ON DELETE SET NULL,
  reward_id UUID REFERENCES public.promotion_rewards(id) ON DELETE SET NULL,
  coupon_code_snapshot TEXT,
  discount_cents_applied INTEGER NOT NULL CHECK (discount_cents_applied >= 0),
  idempotency_key TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.loyalty_ledger (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  customer_id UUID NOT NULL REFERENCES public.customers(id) ON DELETE CASCADE,
  punch_card_id UUID REFERENCES public.punch_cards(id) ON DELETE SET NULL,
  order_id UUID REFERENCES public.orders(id) ON DELETE SET NULL,
  actor_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  delta_stamps INTEGER NOT NULL,
  reason public.loyalty_reason NOT NULL,
  idempotency_key TEXT NOT NULL UNIQUE,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 6. AUDITORÍA Y TRAZABILIDAD
-- ----------------------------------------------------------------------------

CREATE TABLE public.audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID REFERENCES public.stores(id) ON DELETE SET NULL,
  order_id UUID REFERENCES public.orders(id) ON DELETE SET NULL,
  actor_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  actor_role public.actor_role NOT NULL DEFAULT 'system',
  action TEXT NOT NULL,
  from_state TEXT,
  to_state TEXT,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 7. HELPERS DE AUTORIZACIÓN / MEMBRESÍA (DESPUÉS DE CREAR store_members)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.is_platform_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.store_members sm
    WHERE sm.user_id = auth.uid()
      AND sm.role = 'admin'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_store_member(p_store_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.store_members sm
    WHERE sm.store_id = p_store_id
      AND sm.user_id = auth.uid()
  ) OR public.is_platform_admin();
$$;

CREATE OR REPLACE FUNCTION public.is_store_owner_or_admin(p_store_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.store_members sm
    WHERE sm.store_id = p_store_id
      AND sm.user_id = auth.uid()
      AND sm.role IN ('owner', 'admin')
  ) OR public.is_platform_admin();
$$;

-- ----------------------------------------------------------------------------
-- 8. MÁQUINA DE ESTADOS DE PEDIDOS (TRIGGER DE INTEGRIDAD)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.enforce_order_state_machine()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'pendiente' THEN
      RAISE EXCEPTION 'Todo pedido nuevo debe iniciar en estado pendiente';
    END IF;
    IF NEW.pos_status NOT IN ('not_sent', 'skipped') THEN
      RAISE EXCEPTION 'Todo pedido nuevo debe iniciar con pos_status not_sent o skipped';
    END IF;
    RETURN NEW;
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status THEN
    IF OLD.status IN ('cancelado', 'completado', 'expirado') THEN
      RAISE EXCEPTION 'El estado % es terminal y no permite transiciones', OLD.status;
    END IF;

    IF OLD.status = 'pendiente' AND NEW.status NOT IN ('confirmado', 'cancelado', 'expirado') THEN
      RAISE EXCEPTION 'Transición inválida de pendiente a %', NEW.status;
    END IF;

    IF OLD.status = 'confirmado' AND NEW.status NOT IN ('listo', 'cancelado') THEN
      RAISE EXCEPTION 'Transición inválida de confirmado a %', NEW.status;
    END IF;

    IF OLD.status = 'listo' AND NEW.status NOT IN ('completado', 'cancelado') THEN
      RAISE EXCEPTION 'Transición inválida de listo a %', NEW.status;
    END IF;

    IF NEW.status = 'confirmado' AND NEW.confirmed_at IS NULL THEN
      NEW.confirmed_at = NOW();
    ELSIF NEW.status = 'completado' AND NEW.completed_at IS NULL THEN
      NEW.completed_at = NOW();
    ELSIF NEW.status = 'cancelado' AND NEW.cancelled_at IS NULL THEN
      NEW.cancelled_at = NOW();
    END IF;
  END IF;

  IF NEW.pos_status IN ('queued', 'sending', 'sent', 'retry_scheduled')
     AND NEW.status NOT IN ('confirmado', 'listo', 'completado') THEN
    RAISE EXCEPTION 'No se puede encolar o enviar a POS un pedido en estado %', NEW.status;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_orders_state_machine
  BEFORE INSERT OR UPDATE ON public.orders
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_order_state_machine();

CREATE TRIGGER trg_stores_updated_at BEFORE UPDATE ON public.stores FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_categories_updated_at BEFORE UPDATE ON public.categories FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_variants_updated_at BEFORE UPDATE ON public.product_variants FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_customers_updated_at BEFORE UPDATE ON public.customers FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_promotions_updated_at BEFORE UPDATE ON public.promotions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_punch_cards_updated_at BEFORE UPDATE ON public.punch_cards FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_rewards_updated_at BEFORE UPDATE ON public.promotion_rewards FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_guards_updated_at BEFORE UPDATE ON public.customer_phone_guards FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON public.orders FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 9. ÍNDICES DE RENDIMIENTO
-- ----------------------------------------------------------------------------

CREATE INDEX idx_stores_active_open ON public.stores (is_active, is_open);
CREATE INDEX idx_categories_store_sort ON public.categories (store_id, sort_order) WHERE is_active = TRUE;
CREATE INDEX idx_products_store_avail ON public.products (store_id, is_available, sort_order) WHERE is_active = TRUE;
CREATE INDEX idx_variants_product ON public.product_variants (product_id) WHERE is_active = TRUE;

CREATE INDEX idx_orders_store_status_created ON public.orders (store_id, status, created_at DESC);
CREATE INDEX idx_orders_pos_retry ON public.orders (pos_status, pos_next_retry_at)
  WHERE pos_status IN ('queued', 'retry_scheduled');
CREATE INDEX idx_orders_customer ON public.orders (customer_id, created_at DESC) WHERE customer_id IS NOT NULL;
CREATE INDEX idx_order_items_order ON public.order_items (order_id);

CREATE INDEX idx_guards_phone_blocked ON public.customer_phone_guards (phone_normalized, blocked_until);
CREATE INDEX idx_punch_cards_customer ON public.punch_cards (customer_id, store_id);
CREATE INDEX idx_rewards_customer_status ON public.promotion_rewards (customer_id, status);
CREATE INDEX idx_loyalty_ledger_customer_store ON public.loyalty_ledger (customer_id, store_id, created_at DESC);
CREATE INDEX idx_audit_logs_store_created ON public.audit_logs (store_id, created_at DESC);

-- ----------------------------------------------------------------------------
-- 10. ROW LEVEL SECURITY (RLS) - NEGACIÓN POR DEFECTO
-- ----------------------------------------------------------------------------

ALTER TABLE public.stores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.store_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.store_secrets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.promotions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.punch_cards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.promotion_rewards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_phone_guards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.promotion_redemptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.loyalty_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY stores_select_public_or_member ON public.stores
  FOR SELECT USING (is_active = TRUE OR public.is_store_member(id));

CREATE POLICY stores_insert_admin ON public.stores
  FOR INSERT WITH CHECK (public.is_platform_admin());

CREATE POLICY stores_update_owner_admin ON public.stores
  FOR UPDATE USING (public.is_store_owner_or_admin(id))
  WITH CHECK (public.is_store_owner_or_admin(id));

CREATE POLICY store_members_select ON public.store_members
  FOR SELECT USING (user_id = auth.uid() OR public.is_store_owner_or_admin(store_id));

CREATE POLICY store_members_manage_admin ON public.store_members
  FOR ALL USING (public.is_platform_admin())
  WITH CHECK (public.is_platform_admin());

-- store_secrets: sin políticas para anon/authenticated (solo service_role)

CREATE POLICY categories_select ON public.categories
  FOR SELECT USING (is_active = TRUE OR public.is_store_member(store_id));

CREATE POLICY categories_write ON public.categories
  FOR ALL USING (public.is_store_member(store_id))
  WITH CHECK (public.is_store_member(store_id));

CREATE POLICY products_select ON public.products
  FOR SELECT USING (is_active = TRUE OR public.is_store_member(store_id));

CREATE POLICY products_write ON public.products
  FOR ALL USING (public.is_store_member(store_id))
  WITH CHECK (public.is_store_member(store_id));

CREATE POLICY variants_select ON public.product_variants
  FOR SELECT USING (is_active = TRUE OR public.is_store_member(store_id));

CREATE POLICY variants_write ON public.product_variants
  FOR ALL USING (public.is_store_member(store_id))
  WITH CHECK (public.is_store_member(store_id));

CREATE POLICY customers_select_self_or_admin ON public.customers
  FOR SELECT USING (auth_user_id = auth.uid() OR public.is_platform_admin());

CREATE POLICY customers_insert_self ON public.customers
  FOR INSERT WITH CHECK (auth_user_id = auth.uid());

CREATE POLICY customers_update_self_or_admin ON public.customers
  FOR UPDATE USING (auth_user_id = auth.uid() OR public.is_platform_admin())
  WITH CHECK (auth_user_id = auth.uid() OR public.is_platform_admin());

CREATE POLICY promotions_select ON public.promotions
  FOR SELECT USING (is_active = TRUE OR public.is_store_member(store_id));

CREATE POLICY promotions_write ON public.promotions
  FOR ALL USING (public.is_store_owner_or_admin(store_id))
  WITH CHECK (public.is_store_owner_or_admin(store_id));

CREATE POLICY punch_cards_select ON public.punch_cards
  FOR SELECT USING (
    public.is_store_member(store_id)
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = punch_cards.customer_id AND c.auth_user_id = auth.uid()
    )
  );

CREATE POLICY punch_cards_write_staff ON public.punch_cards
  FOR ALL USING (public.is_store_member(store_id))
  WITH CHECK (public.is_store_member(store_id));

CREATE POLICY rewards_select ON public.promotion_rewards
  FOR SELECT USING (
    public.is_store_member(store_id)
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = promotion_rewards.customer_id AND c.auth_user_id = auth.uid()
    )
  );

CREATE POLICY rewards_write_staff ON public.promotion_rewards
  FOR ALL USING (public.is_store_member(store_id))
  WITH CHECK (public.is_store_member(store_id));

CREATE POLICY guards_member_only ON public.customer_phone_guards
  FOR ALL USING (
    public.is_platform_admin()
    OR (store_id IS NOT NULL AND public.is_store_member(store_id))
  )
  WITH CHECK (
    public.is_platform_admin()
    OR (store_id IS NOT NULL AND public.is_store_member(store_id))
  );

CREATE POLICY orders_select ON public.orders
  FOR SELECT USING (
    public.is_store_member(store_id)
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = orders.customer_id AND c.auth_user_id = auth.uid()
    )
  );

CREATE POLICY orders_update_member ON public.orders
  FOR UPDATE USING (public.is_store_member(store_id))
  WITH CHECK (public.is_store_member(store_id));

CREATE POLICY order_items_select ON public.order_items
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id
        AND (
          public.is_store_member(o.store_id)
          OR EXISTS (
            SELECT 1 FROM public.customers c
            WHERE c.id = o.customer_id AND c.auth_user_id = auth.uid()
          )
        )
    )
  );

CREATE POLICY redemptions_select ON public.promotion_redemptions
  FOR SELECT USING (
    public.is_store_member(store_id)
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = promotion_redemptions.customer_id AND c.auth_user_id = auth.uid()
    )
  );

CREATE POLICY loyalty_ledger_select ON public.loyalty_ledger
  FOR SELECT USING (
    public.is_store_member(store_id)
    OR EXISTS (
      SELECT 1 FROM public.customers c
      WHERE c.id = loyalty_ledger.customer_id AND c.auth_user_id = auth.uid()
    )
  );

CREATE POLICY audit_logs_select ON public.audit_logs
  FOR SELECT USING (
    public.is_platform_admin()
    OR (store_id IS NOT NULL AND public.is_store_member(store_id))
  );

COMMIT;