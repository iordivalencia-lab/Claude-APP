-- ============================================================================
-- 002_order_rpcs.sql
-- Funciones RPC seguras (SECURITY DEFINER) para pedidos invitados y autent.
-- Requiere: 001_schema.sql
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. CREAR PEDIDO CON RECÁLCULO EN SERVIDOR Y ANTI-SPAM
-- ----------------------------------------------------------------------------
-- p_items formato esperado:
-- [
--   { "variant_id": "uuid", "quantity": 2, "line_notes": "sin cebolla" }
-- ]

CREATE OR REPLACE FUNCTION public.create_order_from_cart(
  p_store_id UUID,
  p_customer_name TEXT,
  p_customer_phone TEXT,
  p_delivery_mode public.delivery_mode,
  p_delivery_address TEXT,
  p_notes TEXT,
  p_payment_method public.payment_method,
  p_cash_tendered_cents INTEGER,
  p_items JSONB,
  p_reward_id UUID DEFAULT NULL,
  p_coupon_code TEXT DEFAULT NULL
)
RETURNS TABLE (
  order_id UUID,
  tracking_token UUID,
  order_number INTEGER,
  order_date DATE,
  subtotal_cents INTEGER,
  discount_cents INTEGER,
  total_cents INTEGER,
  status public.order_status,
  requires_phone_verification BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_store public.stores%ROWTYPE;
  v_phone TEXT;
  v_clean_name TEXT;
  v_customer_id UUID;
  v_guard public.customer_phone_guards%ROWTYPE;
  v_risk_level public.guard_level := 'green';
  v_requires_verify BOOLEAN := FALSE;
  v_recent_count INTEGER := 0;

  v_order_id UUID;
  v_tracking_token UUID;
  v_order_date DATE := CURRENT_DATE;
  v_order_number INTEGER;

  v_item JSONB;
  v_variant_id UUID;
  v_qty INTEGER;
  v_line_notes TEXT;

  v_variant RECORD;
  v_subtotal_cents INTEGER := 0;
  v_discount_cents INTEGER := 0;
  v_total_cents INTEGER := 0;
  v_promo_snapshot JSONB := NULL;
  v_reward public.promotion_rewards%ROWTYPE;
  v_promo public.promotions%ROWTYPE;
  v_coupon public.promotions%ROWTYPE;
BEGIN
  -- 1. Validar tienda activa y abierta
  SELECT * INTO v_store
  FROM public.stores
  WHERE id = p_store_id
  FOR SHARE;

  IF NOT FOUND OR NOT v_store.is_active THEN
    RAISE EXCEPTION 'La tienda no existe o no está activa';
  END IF;

  IF NOT v_store.is_open THEN
    RAISE EXCEPTION 'La tienda está cerrada en este momento';
  END IF;

  -- 2. Validar datos básicos del cliente
  v_clean_name := btrim(COALESCE(p_customer_name, ''));
  v_phone := regexp_replace(COALESCE(p_customer_phone, ''), '[^0-9]', '', 'g');

  IF char_length(v_clean_name) < 2 THEN
    RAISE EXCEPTION 'Ingresa un nombre válido para el pedido';
  END IF;

  IF v_phone !~ '^[0-9]{10}$' THEN
    RAISE EXCEPTION 'Ingresa un teléfono válido de 10 dígitos';
  END IF;

  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'El carrito no puede estar vacío';
  END IF;

  -- Validar método de pago habilitado en Fase 1/2
  IF p_payment_method = 'cash' AND NOT COALESCE((v_store.payment_config->>'cash_enabled')::BOOLEAN, TRUE) THEN
    RAISE EXCEPTION 'El pago en efectivo no está habilitado para esta tienda';
  ELSIF p_payment_method = 'transfer' AND NOT COALESCE((v_store.payment_config->>'transfer_enabled')::BOOLEAN, FALSE) THEN
    RAISE EXCEPTION 'La transferencia no está habilitada para esta tienda';
  ELSIF p_payment_method = 'card_on_delivery' AND NOT COALESCE((v_store.payment_config->>'card_on_delivery_enabled')::BOOLEAN, FALSE) THEN
    RAISE EXCEPTION 'El pago con terminal no está habilitado para esta tienda';
  ELSIF p_payment_method = 'payment_link' AND NOT COALESCE((v_store.payment_config->>'payment_link_enabled')::BOOLEAN, FALSE) THEN
    RAISE EXCEPTION 'El link de pago no está habilitado para esta tienda';
  END IF;

  IF p_delivery_mode = 'delivery' AND char_length(btrim(COALESCE(p_delivery_address, ''))) < 4 THEN
    RAISE EXCEPTION 'Indica una referencia o dirección para entrega';
  END IF;

  -- 3. Vincular perfil de cliente autenticado si existe
  IF auth.uid() IS NOT NULL THEN
    SELECT id INTO v_customer_id
    FROM public.customers
    WHERE auth_user_id = auth.uid();
  END IF;

  -- 4. Semáforo anti-spam (customer_phone_guards) y límite de ráfaga (máx. 2 en 10 min)
  SELECT * INTO v_guard
  FROM public.customer_phone_guards
  WHERE phone_normalized = v_phone
    AND store_id = p_store_id
  FOR UPDATE;

  IF FOUND THEN
    IF v_guard.blocked_until IS NOT NULL AND v_guard.blocked_until > NOW() THEN
      RAISE EXCEPTION 'Este teléfono tiene un bloqueo temporal. Intenta más tarde o contacta por WhatsApp.';
    END IF;

    IF v_guard.last_order_at IS NOT NULL AND v_guard.last_order_at > NOW() - INTERVAL '10 minutes' THEN
      v_recent_count := v_guard.recent_orders_count + 1;
      IF v_recent_count > 2 THEN
        RAISE EXCEPTION 'Has alcanzado el límite de pedidos recientes. Espera unos minutos para enviar otro.';
      END IF;
    ELSE
      v_recent_count := 1;
    END IF;

    v_risk_level := v_guard.risk_level;
    v_requires_verify := (v_guard.risk_level IN ('yellow', 'red') OR v_guard.completed_orders_count = 0);
  ELSE
    v_recent_count := 1;
    v_requires_verify := TRUE; -- primer pedido en la tienda: prudencia ligera
  END IF;

  -- 5. Calcular subtotal real desde BD (nunca confiar en el cliente)
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_variant_id := (v_item->>'variant_id')::UUID;
    v_qty := COALESCE((v_item->>'quantity')::INTEGER, 0);
    v_line_notes := NULLIF(btrim(COALESCE(v_item->>'line_notes', '')), '');

    IF v_variant_id IS NULL OR v_qty <= 0 OR v_qty > 50 THEN
      RAISE EXCEPTION 'Ítem o cantidad inválida en el carrito';
    END IF;

    SELECT
      pv.id AS variant_id,
      pv.name AS variant_name,
      pv.price_cents,
      pv.is_active AS variant_active,
      p.id AS product_id,
      p.name AS product_name,
      p.is_available,
      p.is_active AS product_active
    INTO v_variant
    FROM public.product_variants pv
    JOIN public.products p ON p.id = pv.product_id
    WHERE pv.id = v_variant_id
      AND pv.store_id = p_store_id
      AND p.store_id = p_store_id;

    IF NOT FOUND OR NOT v_variant.product_active OR NOT v_variant.variant_active THEN
      RAISE EXCEPTION 'Uno de los productos seleccionados ya no está disponible en el menú';
    END IF;

    IF NOT v_variant.is_available THEN
      RAISE EXCEPTION 'El platillo "%" se acaba de agotar', v_variant.product_name;
    END IF;

    v_subtotal_cents := v_subtotal_cents + (v_variant.price_cents * v_qty);
  END LOOP;

  -- Validar efectivo entregado si aplica
  IF p_payment_method = 'cash' AND p_cash_tendered_cents IS NOT NULL THEN
    IF p_cash_tendered_cents < v_subtotal_cents THEN
      RAISE EXCEPTION 'El monto con el que pagas es menor al subtotal del pedido';
    END IF;
  END IF;

  -- 6. Validar recompensa de tarjeta de sellos (si se solicita) y reservarla
  IF p_reward_id IS NOT NULL THEN
    IF v_customer_id IS NULL THEN
      RAISE EXCEPTION 'Debes iniciar sesión para canjear una recompensa de tarjeta';
    END IF;

    SELECT * INTO v_reward
    FROM public.promotion_rewards
    WHERE id = p_reward_id
      AND store_id = p_store_id
      AND customer_id = v_customer_id
    FOR UPDATE;

    IF NOT FOUND OR v_reward.status <> 'available' THEN
      RAISE EXCEPTION 'La recompensa seleccionada no está disponible';
    END IF;

    IF v_reward.expires_at IS NOT NULL AND v_reward.expires_at <= NOW() THEN
      RAISE EXCEPTION 'La recompensa seleccionada ya expiró';
    END IF;

    SELECT * INTO v_promo
    FROM public.promotions
    WHERE id = v_reward.promotion_id
      AND is_active = TRUE;

    IF FOUND THEN
      v_discount_cents := LEAST(
        v_subtotal_cents,
        COALESCE((v_promo.rules->>'reward_discount_cents')::INTEGER, 0)
      );
      v_promo_snapshot := jsonb_build_object(
        'type', v_promo.type,
        'promotion_id', v_promo.id,
        'reward_id', v_reward.id,
        'name', v_promo.name
      );
    END IF;
  END IF;

  -- 7. Validación base de cupón (si aplica y no se bloqueó por no acumulable)
  IF p_coupon_code IS NOT NULL AND btrim(p_coupon_code) <> '' THEN
    IF p_reward_id IS NOT NULL AND COALESCE(v_promo.stackable, FALSE) = FALSE THEN
      RAISE EXCEPTION 'Esta recompensa no es acumulable con cupones';
    END IF;

    SELECT * INTO v_coupon
    FROM public.promotions
    WHERE store_id = p_store_id
      AND type = 'coupon'
      AND UPPER(code) = UPPER(btrim(p_coupon_code))
      AND is_active = TRUE
      AND (starts_at IS NULL OR starts_at <= NOW())
      AND (ends_at IS NULL OR ends_at >= NOW());

    IF NOT FOUND THEN
      RAISE EXCEPTION 'El cupón ingresado no es válido o ya venció';
    END IF;

    IF COALESCE((v_coupon.rules->>'discount_type'), '') = 'fixed' THEN
      v_discount_cents := LEAST(
        v_subtotal_cents,
        v_discount_cents + COALESCE((v_coupon.rules->>'discount_value_cents')::INTEGER, 0)
      );
    ELSIF COALESCE((v_coupon.rules->>'discount_type'), '') = 'percent' THEN
      v_discount_cents := LEAST(
        v_subtotal_cents,
        v_discount_cents + (
          (v_subtotal_cents * COALESCE((v_coupon.rules->>'discount_value_pct')::INTEGER, 0)) / 100
        )
      );
    END IF;

    v_promo_snapshot := COALESCE(v_promo_snapshot, '{}'::jsonb) || jsonb_build_object(
      'coupon_code', UPPER(btrim(p_coupon_code)),
      'coupon_promotion_id', v_coupon.id
    );
  END IF;

  v_total_cents := GREATEST(0, v_subtotal_cents - v_discount_cents);

  -- 8. Calcular folio diario por tienda
  SELECT COALESCE(MAX(order_number), 0) + 1
  INTO v_order_number
  FROM public.orders
  WHERE store_id = p_store_id
    AND order_date = v_order_date;

  -- 9. Insertar pedido en estado 'pendiente' y pos_status 'not_sent'
  INSERT INTO public.orders (
    store_id,
    customer_id,
    order_number,
    order_date,
    customer_name,
    customer_phone,
    delivery_mode,
    delivery_address,
    notes,
    payment_method,
    payment_status,
    cash_tendered_cents,
    subtotal_cents,
    discount_cents,
    total_cents,
    promo_summary_snapshot,
    status,
    requires_phone_verification,
    pos_status
  )
  VALUES (
    p_store_id,
    v_customer_id,
    v_order_number,
    v_order_date,
    v_clean_name,
    v_phone,
    p_delivery_mode,
    NULLIF(btrim(COALESCE(p_delivery_address, '')), ''),
    NULLIF(btrim(COALESCE(p_notes, '')), ''),
    p_payment_method,
    'pending_collection',
    p_cash_tendered_cents,
    v_subtotal_cents,
    v_discount_cents,
    v_total_cents,
    v_promo_snapshot,
    'pendiente',
    v_requires_verify,
    CASE WHEN v_store.pos_enabled THEN 'not_sent' ELSE 'skipped' END
  )
  RETURNING id, tracking_token INTO v_order_id, v_tracking_token;

  -- 10. Insertar snapshots de order_items
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_variant_id := (v_item->>'variant_id')::UUID;
    v_qty := (v_item->>'quantity')::INTEGER;
    v_line_notes := NULLIF(btrim(COALESCE(v_item->>'line_notes', '')), '');

    SELECT
      pv.id AS variant_id,
      pv.name AS variant_name,
      pv.price_cents,
      p.id AS product_id,
      p.name AS product_name
    INTO v_variant
    FROM public.product_variants pv
    JOIN public.products p ON p.id = pv.product_id
    WHERE pv.id = v_variant_id;

    INSERT INTO public.order_items (
      order_id,
      store_id,
      product_id,
      variant_id,
      product_name_snapshot,
      variant_name_snapshot,
      unit_price_cents_snapshot,
      quantity,
      line_notes
    )
    VALUES (
      v_order_id,
      p_store_id,
      v_variant.product_id,
      v_variant.variant_id,
      v_variant.product_name,
      v_variant.variant_name,
      v_variant.price_cents,
      v_qty,
      v_line_notes
    );
  END LOOP;

  -- 11. Reservar recompensa si se usó
  IF p_reward_id IS NOT NULL THEN
    UPDATE public.promotion_rewards
    SET status = 'reserved',
        reserved_by_order_id = v_order_id
    WHERE id = p_reward_id
      AND status = 'available';

    INSERT INTO public.promotion_redemptions (
      store_id,
      promotion_id,
      order_id,
      customer_id,
      reward_id,
      discount_cents_applied,
      idempotency_key
    )
    VALUES (
      p_store_id,
      v_reward.promotion_id,
      v_order_id,
      v_customer_id,
      p_reward_id,
      v_discount_cents,
      'redeem:order:' || v_order_id::TEXT || ':reward:' || p_reward_id::TEXT
    );
  END IF;

  -- 12. Actualizar guardia anti-spam
  INSERT INTO public.customer_phone_guards (
    phone_normalized,
    store_id,
    risk_level,
    recent_orders_count,
    last_order_at
  )
  VALUES (
    v_phone,
    p_store_id,
    v_risk_level,
    v_recent_count,
    NOW()
  )
  ON CONFLICT (phone_normalized, (COALESCE(store_id, '00000000-0000-0000-0000-000000000000'::uuid)))
  DO UPDATE SET
    recent_orders_count = EXCLUDED.recent_orders_count,
    last_order_at = NOW();

  -- 13. Auditoría
  INSERT INTO public.audit_logs (
    store_id,
    order_id,
    actor_user_id,
    actor_role,
    action,
    to_state,
    metadata
  )
  VALUES (
    p_store_id,
    v_order_id,
    auth.uid(),
    CASE WHEN auth.uid() IS NULL THEN 'anon' ELSE 'customer' END,
    'order_created',
    'pendiente',
    jsonb_build_object(
      'order_number', v_order_number,
      'subtotal_cents', v_subtotal_cents,
      'discount_cents', v_discount_cents,
      'total_cents', v_total_cents,
      'risk_level', v_risk_level
    )
  );

  RETURN QUERY
  SELECT
    v_order_id,
    v_tracking_token,
    v_order_number,
    v_order_date,
    v_subtotal_cents,
    v_discount_cents,
    v_total_cents,
    'pendiente'::public.order_status,
    v_requires_verify;
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. SEGUIMIENTO POR TRACKING_TOKEN (SIN EXPONER DATOS SENSIBLES)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.get_order_by_tracking_token(
  p_tracking_token UUID
)
RETURNS TABLE (
  order_number INTEGER,
  order_date DATE,
  store_name TEXT,
  store_slug TEXT,
  store_phone TEXT,
  store_whatsapp TEXT,
  delivery_mode public.delivery_mode,
  payment_method public.payment_method,
  payment_status public.payment_status,
  subtotal_cents INTEGER,
  discount_cents INTEGER,
  total_cents INTEGER,
  status public.order_status,
  cancel_reason TEXT,
  created_at TIMESTAMPTZ,
  confirmed_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  items JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    o.order_number,
    o.order_date,
    s.name AS store_name,
    s.slug AS store_slug,
    s.phone AS store_phone,
    s.whatsapp_number AS store_whatsapp,
    o.delivery_mode,
    o.payment_method,
    o.payment_status,
    o.subtotal_cents,
    o.discount_cents,
    o.total_cents,
    o.status,
    o.cancel_reason,
    o.created_at,
    o.confirmed_at,
    o.completed_at,
    COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'product_name', oi.product_name_snapshot,
            'variant_name', oi.variant_name_snapshot,
            'unit_price_cents', oi.unit_price_cents_snapshot,
            'quantity', oi.quantity,
            'line_notes', oi.line_notes
          )
          ORDER BY oi.created_at
        )
        FROM public.order_items oi
        WHERE oi.order_id = o.id
      ),
      '[]'::jsonb
    ) AS items
  FROM public.orders o
  JOIN public.stores s ON s.id = o.store_id
  WHERE o.tracking_token = p_tracking_token;
END;
$$;

-- Permisos mínimos de ejecución
REVOKE ALL ON FUNCTION public.create_order_from_cart(
  UUID, TEXT, TEXT, public.delivery_mode, TEXT, TEXT,
  public.payment_method, INTEGER, JSONB, UUID, TEXT
) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_order_from_cart(
  UUID, TEXT, TEXT, public.delivery_mode, TEXT, TEXT,
  public.payment_method, INTEGER, JSONB, UUID, TEXT
) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.get_order_by_tracking_token(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_order_by_tracking_token(UUID) TO anon, authenticated;

COMMIT;