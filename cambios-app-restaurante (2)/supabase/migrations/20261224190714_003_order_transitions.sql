-- ============================================================================
-- 003_order_transitions.sql
-- Transiciones seguras de pedidos: confirmar (+cola POS), cancelar (+guardias/
-- recompensas/reversión) y completar (+sellado automático).
-- Requiere: 001_schema.sql, 002_order_rpcs.sql
-- ============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.enforce_order_state_machine()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $fn$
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
    IF OLD.status IN ('cancelado', 'expirado') OR (OLD.status = 'completado' AND NEW.status <> 'cancelado') THEN
      RAISE EXCEPTION 'El estado % es terminal y no permite esta transición', OLD.status;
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
     AND NEW.status NOT IN ('confirmado', 'listo', 'completado', 'cancelado') THEN
    RAISE EXCEPTION 'No se puede encolar o enviar a POS un pedido en estado %', NEW.status;
  END IF;

  RETURN NEW;
END;
$fn$;

-- ----------------------------------------------------------------------------
-- 1. CONFIRMAR PEDIDO Y ENCOLAR PUENTE LOYVERSE (SIN INVENTARIOS)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.confirm_order_and_queue_pos(
  p_order_id UUID
)
RETURNS TABLE (
  order_id UUID,
  status public.order_status,
  pos_status public.pos_status,
  pos_idempotency_key TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_store public.stores%ROWTYPE;
  v_idempotency_key TEXT;
  v_next_pos_status public.pos_status;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Autenticación requerida';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;

  IF NOT public.is_store_member(v_order.store_id) THEN
    RAISE EXCEPTION 'No tienes permisos sobre esta tienda';
  END IF;

  SELECT * INTO v_store
  FROM public.stores
  WHERE id = v_order.store_id;

  IF v_order.status <> 'pendiente' THEN
    RAISE EXCEPTION 'Solo se pueden confirmar pedidos en estado pendiente (actual: %)', v_order.status;
  END IF;

  v_idempotency_key := COALESCE(
    v_order.pos_idempotency_key,
    'order:' || v_order.id::TEXT || ':confirm'
  );

  IF v_store.pos_enabled THEN
    IF v_order.pos_status = 'sent' THEN
      v_next_pos_status := 'sent';
    ELSE
      v_next_pos_status := 'queued';
    END IF;
  ELSE
    v_next_pos_status := 'skipped';
  END IF;

  UPDATE public.orders
  SET
    status = 'confirmado',
    confirmed_at = COALESCE(confirmed_at, NOW()),
    pos_idempotency_key = v_idempotency_key,
    pos_status = v_next_pos_status,
    pos_next_retry_at = CASE
      WHEN v_next_pos_status = 'queued' THEN NOW()
      ELSE pos_next_retry_at
    END,
    pos_last_error = CASE
      WHEN v_next_pos_status = 'queued' THEN NULL
      ELSE pos_last_error
    END
  WHERE id = v_order.id;

  INSERT INTO public.audit_logs (
    store_id,
    order_id,
    actor_user_id,
    actor_role,
    action,
    from_state,
    to_state,
    metadata
  )
  VALUES (
    v_order.store_id,
    v_order.id,
    auth.uid(),
    CASE WHEN public.is_platform_admin() THEN 'admin' ELSE 'owner' END,
    'order_confirmed',
    'pendiente',
    'confirmado',
    jsonb_build_object(
      'pos_status', v_next_pos_status,
      'pos_idempotency_key', v_idempotency_key
    )
  );

  RETURN QUERY
  SELECT
    v_order.id,
    'confirmado'::public.order_status,
    v_next_pos_status,
    v_idempotency_key;
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. CANCELAR PEDIDO (LIBERA RECOMPENSAS, SEMÁFORO Y TRAZABILIDAD POS)
-- ----------------------------------------------------------------------------
-- p_penalty_mode:
--   'none'       -> agotado, cocina cerrada, error de captura o cliente pidió cancelar
--   'no_show'    -> no contestó / no recogió (incrementa cancel_count)
--   'abuse'      -> broma / spam (incrementa cancel_count + bloqueo temporal escalonado)

CREATE OR REPLACE FUNCTION public.cancel_order_with_side_effects(
  p_order_id UUID,
  p_cancel_reason TEXT,
  p_penalty_mode TEXT DEFAULT 'none'
)
RETURNS TABLE (
  order_id UUID,
  status public.order_status,
  rewards_released INTEGER,
  guard_blocked_until TIMESTAMPTZ,
  pos_manual_adjustment_required BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_guard public.customer_phone_guards%ROWTYPE;
  v_released_count INTEGER := 0;
  v_new_cancel_count INTEGER := 0;
  v_new_risk public.guard_level := 'green';
  v_blocked_until TIMESTAMPTZ := NULL;
  v_pos_needs_manual BOOLEAN := FALSE;
  v_card public.punch_cards%ROWTYPE;
  v_rev_key TEXT;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Autenticación requerida';
  END IF;

  IF p_penalty_mode IS NULL OR p_penalty_mode NOT IN ('none', 'no_show', 'abuse') THEN
    RAISE EXCEPTION 'Modo de penalización inválido: %', p_penalty_mode;
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;

  IF NOT public.is_store_member(v_order.store_id) THEN
    RAISE EXCEPTION 'No tienes permisos sobre esta tienda';
  END IF;

  IF v_order.status IN ('cancelado', 'expirado') THEN
    RAISE EXCEPTION 'El pedido ya está en estado %', v_order.status;
  END IF;

  -- Si ya había ticket enviado o en cola de Loyverse, marcar alerta para ajuste en caja
  v_pos_needs_manual := (v_order.pos_status IN ('queued', 'sending', 'sent', 'retry_scheduled'));

  -- 1. Liberar recompensas reservadas para este pedido
  UPDATE public.promotion_rewards
  SET
    status = 'available',
    reserved_by_order_id = NULL
  WHERE reserved_by_order_id = v_order.id
    AND status = 'reserved';

  GET DIAGNOSTICS v_released_count = ROW_COUNT;

  -- 2. Si el pedido ya estaba completado, revertir sello automático con asiento idempotente
  IF v_order.status = 'completado' AND v_order.customer_id IS NOT NULL THEN
    v_rev_key := 'reversal:order:' || v_order.id::TEXT;

    INSERT INTO public.loyalty_ledger (
      store_id,
      customer_id,
      order_id,
      actor_user_id,
      delta_stamps,
      reason,
      idempotency_key,
      notes
    )
    VALUES (
      v_order.store_id,
      v_order.customer_id,
      v_order.id,
      auth.uid(),
      -1,
      'reversal_cancel',
      v_rev_key,
      'Reversión por cancelación posterior a completado'
    )
    ON CONFLICT (idempotency_key) DO NOTHING;

    IF FOUND THEN
      SELECT * INTO v_card
      FROM public.punch_cards
      WHERE store_id = v_order.store_id
        AND customer_id = v_order.customer_id
        AND status = 'active'
      ORDER BY created_at DESC
      LIMIT 1
      FOR UPDATE;

      IF FOUND AND v_card.stamps_count > 0 THEN
        UPDATE public.punch_cards
        SET stamps_count = stamps_count - 1
        WHERE id = v_card.id;
      END IF;
    END IF;
  END IF;

  -- 3. Actualizar pedido a cancelado (y frenar reintentos automáticos si no se envió aún)
  UPDATE public.orders
  SET
    status = 'cancelado',
    cancel_reason = COALESCE(NULLIF(btrim(COALESCE(p_cancel_reason, '')), ''), 'Cancelado por el local'),
    cancelled_at = COALESCE(cancelled_at, NOW()),
    pos_status = CASE
      WHEN pos_status IN ('queued', 'sending', 'retry_scheduled') THEN 'failed_manual'
      ELSE pos_status
    END,
    pos_next_retry_at = NULL
  WHERE id = v_order.id;

  -- 4. Actualizar semáforo solo si hubo no-show o abuso/broma
  IF p_penalty_mode IN ('no_show', 'abuse') THEN
    SELECT * INTO v_guard
    FROM public.customer_phone_guards
    WHERE phone_normalized = v_order.customer_phone
      AND store_id = v_order.store_id
    FOR UPDATE;

    v_new_cancel_count := COALESCE(v_guard.cancel_count, 0) + 1;

    IF p_penalty_mode = 'abuse' OR v_new_cancel_count >= 3 THEN
      v_new_risk := 'red';
      v_blocked_until := NOW() + CASE
        WHEN v_new_cancel_count >= 4 THEN INTERVAL '7 days'
        ELSE INTERVAL '24 hours'
      END;
    ELSE
      v_new_risk := 'yellow';
      v_blocked_until := v_guard.blocked_until;
    END IF;

    INSERT INTO public.customer_phone_guards (
      phone_normalized,
      store_id,
      risk_level,
      completed_orders_count,
      cancel_count,
      blocked_until,
      last_order_at
    )
    VALUES (
      v_order.customer_phone,
      v_order.store_id,
      v_new_risk,
      COALESCE(v_guard.completed_orders_count, 0),
      v_new_cancel_count,
      v_blocked_until,
      NOW()
    )
    ON CONFLICT (phone_normalized, (COALESCE(store_id, '00000000-0000-0000-0000-000000000000'::uuid)))
    DO UPDATE SET
      risk_level = EXCLUDED.risk_level,
      cancel_count = EXCLUDED.cancel_count,
      blocked_until = EXCLUDED.blocked_until,
      last_order_at = NOW();
  END IF;

  -- 5. Auditoría
  INSERT INTO public.audit_logs (
    store_id,
    order_id,
    actor_user_id,
    actor_role,
    action,
    from_state,
    to_state,
    metadata
  )
  VALUES (
    v_order.store_id,
    v_order.id,
    auth.uid(),
    CASE WHEN public.is_platform_admin() THEN 'admin' ELSE 'owner' END,
    'order_cancelled',
    v_order.status::TEXT,
    'cancelado',
    jsonb_build_object(
      'cancel_reason', p_cancel_reason,
      'penalty_mode', p_penalty_mode,
      'rewards_released', v_released_count,
      'pos_manual_adjustment_required', v_pos_needs_manual
    )
  );

  RETURN QUERY
  SELECT
    v_order.id,
    'cancelado'::public.order_status,
    v_released_count,
    v_blocked_until,
    v_pos_needs_manual;
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. COMPLETAR PEDIDO + CONSUMIR RECOMPENSA RESERVADA + SELLADO AUTOMÁTICO
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.complete_order_and_stamp(
  p_order_id UUID
)
RETURNS TABLE (
  order_id UUID,
  status public.order_status,
  stamp_awarded BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_store public.stores%ROWTYPE;
  v_promo public.promotions%ROWTYPE;
  v_card public.punch_cards%ROWTYPE;
  v_min_order_cents INTEGER := 0;
  v_stamp_key TEXT;
  v_awarded BOOLEAN := FALSE;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Autenticación requerida';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado';
  END IF;

  IF NOT public.is_store_member(v_order.store_id) THEN
    RAISE EXCEPTION 'No tienes permisos sobre esta tienda';
  END IF;

  IF v_order.status NOT IN ('confirmado', 'listo') THEN
    RAISE EXCEPTION 'Solo se pueden completar pedidos confirmados o listos (actual: %)', v_order.status;
  END IF;

  SELECT * INTO v_store
  FROM public.stores
  WHERE id = v_order.store_id;

  -- 1. Marcar pedido como completado
  UPDATE public.orders
  SET
    status = 'completado',
    completed_at = COALESCE(completed_at, NOW())
  WHERE id = v_order.id;

  -- 2. Consumir recompensas reservadas por este pedido
  UPDATE public.promotion_rewards
  SET
    status = 'redeemed',
    redeemed_at = COALESCE(redeemed_at, NOW())
  WHERE reserved_by_order_id = v_order.id
    AND status = 'reserved';

  -- 3. Actualizar contador positivo en guardián
  INSERT INTO public.customer_phone_guards (
    phone_normalized,
    store_id,
    risk_level,
    completed_orders_count,
    last_order_at
  )
  VALUES (
    v_order.customer_phone,
    v_order.store_id,
    'green',
    1,
    NOW()
  )
  ON CONFLICT (phone_normalized, COALESCE(store_id, '00000000-0000-0000-0000-000000000000'::uuid))
  DO UPDATE SET
    completed_orders_count = public.customer_phone_guards.completed_orders_count + 1,
    risk_level = CASE
      WHEN public.customer_phone_guards.risk_level = 'yellow'
           AND public.customer_phone_guards.completed_orders_count + 1 >= 3
      THEN 'green'
      ELSE public.customer_phone_guards.risk_level
    END,
    last_order_at = NOW();

  -- 4. Sellado automático si la tarjeta está activa y el cliente tiene cuenta
  IF v_store.loyalty_card_enabled AND v_order.customer_id IS NOT NULL THEN
    SELECT * INTO v_promo
    FROM public.promotions
    WHERE store_id = v_order.store_id
      AND type = 'punch_card'
      AND is_active = TRUE
    ORDER BY priority ASC, created_at ASC
    LIMIT 1;

    IF FOUND THEN
      v_min_order_cents := COALESCE((v_promo.rules->>'min_order_cents')::INTEGER, 0);

      IF v_order.total_cents >= v_min_order_cents THEN
        v_stamp_key := 'stamp:order:' || v_order.id::TEXT;

        INSERT INTO public.loyalty_ledger (
          store_id,
          customer_id,
          order_id,
          actor_user_id,
          delta_stamps,
          reason,
          idempotency_key,
          notes
        )
        VALUES (
          v_order.store_id,
          v_order.customer_id,
          v_order.id,
          auth.uid(),
          1,
          'order_completed',
          v_stamp_key,
          'Sello automático por pedido completado'
        )
        ON CONFLICT (idempotency_key) DO NOTHING;

        IF FOUND THEN
          v_awarded := TRUE;

          SELECT * INTO v_card
          FROM public.punch_cards
          WHERE store_id = v_order.store_id
            AND promotion_id = v_promo.id
            AND customer_id = v_order.customer_id
          FOR UPDATE;

          IF NOT FOUND THEN
            INSERT INTO public.punch_cards (
              store_id,
              promotion_id,
              customer_id,
              stamps_count,
              target_stamps,
              status,
              last_stamp_at
            )
            VALUES (
              v_order.store_id,
              v_promo.id,
              v_order.customer_id,
              1,
              GREATEST(1, COALESCE((v_promo.rules->>'stamps_required')::INTEGER, 6)),
              'active',
              NOW()
            );
          ELSE
            UPDATE public.punch_cards
            SET
              stamps_count = stamps_count + 1,
              status = CASE
                WHEN stamps_count + 1 >= target_stamps THEN 'completed'
                ELSE status
              END,
              last_stamp_at = NOW()
            WHERE id = v_card.id;
          END IF;
        END IF;
      END IF;
    END IF;
  END IF;

  INSERT INTO public.audit_logs (
    store_id,
    order_id,
    actor_user_id,
    actor_role,
    action,
    from_state,
    to_state,
    metadata
  )
  VALUES (
    v_order.store_id,
    v_order.id,
    auth.uid(),
    CASE WHEN public.is_platform_admin() THEN 'admin' ELSE 'owner' END,
    'order_completed',
    v_order.status::TEXT,
    'completado',
    jsonb_build_object('stamp_awarded', v_awarded)
  );

  RETURN QUERY
  SELECT
    v_order.id,
    'completado'::public.order_status,
    v_awarded;
END;
$$;

REVOKE ALL ON FUNCTION public.confirm_order_and_queue_pos(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.confirm_order_and_queue_pos(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.cancel_order_with_side_effects(UUID, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cancel_order_with_side_effects(UUID, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.complete_order_and_stamp(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.complete_order_and_stamp(UUID) TO authenticated;

COMMIT;