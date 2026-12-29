-- ============================================================================
-- 004_loyalty_reward_issuance.sql (FINAL)
-- Emisión idempotente de promotion_rewards, apertura de nuevo ciclo en
-- punch_cards y sellado asistido en mostrador con límite de frecuencia.
-- Requiere: 001_schema.sql, 002_order_rpcs.sql, 003_order_transitions.sql
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. AJUSTE DE ÍNDICES PARA MÚLTIPLES CICLOS + IDEMPOTENCIA DE PREMIOS
-- ----------------------------------------------------------------------------

ALTER TABLE public.punch_cards
  DROP CONSTRAINT IF EXISTS punch_cards_unique_active_cycle;
DROP INDEX IF EXISTS public.punch_cards_unique_active_cycle;

CREATE UNIQUE INDEX IF NOT EXISTS uq_punch_cards_one_active
  ON public.punch_cards (store_id, promotion_id, customer_id)
  WHERE status = 'active';

CREATE UNIQUE INDEX IF NOT EXISTS uq_promotion_rewards_source_card
  ON public.promotion_rewards (source_punch_card_id)
  WHERE source_punch_card_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 2. HELPER DE ROL REAL PARA AUDITORÍA
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.resolve_store_actor_role(p_store_id UUID)
RETURNS public.actor_role
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(
    (
      SELECT CASE sm.role
        WHEN 'admin' THEN 'admin'::public.actor_role
        WHEN 'owner' THEN 'owner'::public.actor_role
        ELSE 'staff'::public.actor_role
      END
      FROM public.store_members sm
      WHERE sm.user_id = auth.uid()
        AND (sm.store_id = p_store_id OR sm.role = 'admin')
      ORDER BY CASE sm.role
        WHEN 'admin' THEN 1
        WHEN 'owner' THEN 2
        ELSE 3
      END
      LIMIT 1
    ),
    CASE WHEN auth.uid() IS NULL THEN 'system'::public.actor_role ELSE 'staff'::public.actor_role END
  );
$$;

-- ----------------------------------------------------------------------------
-- 3. EMITIR RECOMPENSA Y ABRIR SIGUIENTE CICLO (IDEMPOTENTE + AUTH ESTRICTA)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.issue_reward_and_rollover_card(
  p_punch_card_id UUID
)
RETURNS TABLE (
  reward_id UUID,
  reward_created BOOLEAN,
  completed_card_id UUID,
  next_card_id UUID,
  carryover_stamps INTEGER
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_card public.punch_cards%ROWTYPE;
  v_promo public.promotions%ROWTYPE;
  v_existing_reward_id UUID;
  v_reward_id UUID;
  v_reward_created BOOLEAN := FALSE;
  v_reward_expiry_days INTEGER := 30;
  v_next_target INTEGER := 6;
  v_carryover INTEGER := 0;
  v_next_card_id UUID;
  v_lock_key BIGINT;
  v_actor_role public.actor_role;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Autenticación requerida';
  END IF;

  SELECT * INTO v_card
  FROM public.punch_cards
  WHERE id = p_punch_card_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Tarjeta de sellos no encontrada';
  END IF;

  IF NOT public.is_store_member(v_card.store_id) THEN
    RAISE EXCEPTION 'No tienes permisos sobre esta tienda';
  END IF;

  v_lock_key := hashtextextended(
    v_card.store_id::TEXT || ':' || v_card.promotion_id::TEXT || ':' || v_card.customer_id::TEXT,
    0
  );
  PERFORM pg_advisory_xact_lock(v_lock_key);

  SELECT * INTO v_card
  FROM public.punch_cards
  WHERE id = p_punch_card_id
  FOR UPDATE;

  IF v_card.status NOT IN ('active', 'completed') THEN
    RAISE EXCEPTION 'La tarjeta no es elegible para emitir recompensa (estado: %)', v_card.status;
  END IF;

  SELECT id INTO v_existing_reward_id
  FROM public.promotion_rewards
  WHERE source_punch_card_id = v_card.id;

  IF FOUND THEN
    SELECT id INTO v_next_card_id
    FROM public.punch_cards
    WHERE store_id = v_card.store_id
      AND promotion_id = v_card.promotion_id
      AND customer_id = v_card.customer_id
      AND status = 'active'
    ORDER BY created_at DESC
    LIMIT 1;

    RETURN QUERY
    SELECT
      v_existing_reward_id,
      FALSE,
      v_card.id,
      v_next_card_id,
      0;
    RETURN;
  END IF;

  IF v_card.stamps_count < v_card.target_stamps THEN
    RAISE EXCEPTION 'La tarjeta aún no alcanza la meta (% / %)', v_card.stamps_count, v_card.target_stamps;
  END IF;

  SELECT * INTO v_promo
  FROM public.promotions
  WHERE id = v_card.promotion_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Promoción asociada no encontrada';
  END IF;

  v_reward_expiry_days := GREATEST(1, COALESCE((v_promo.rules->>'reward_expiry_days')::INTEGER, 30));
  v_next_target := GREATEST(1, COALESCE((v_promo.rules->>'stamps_required')::INTEGER, v_card.target_stamps));
  v_carryover := GREATEST(0, v_card.stamps_count - v_card.target_stamps);

  IF v_card.status <> 'completed' THEN
    UPDATE public.punch_cards
    SET
      status = 'completed',
      stamps_count = v_card.target_stamps
    WHERE id = v_card.id;
  END IF;

  INSERT INTO public.promotion_rewards (
    store_id,
    promotion_id,
    customer_id,
    source_punch_card_id,
    status,
    expires_at
  )
  VALUES (
    v_card.store_id,
    v_card.promotion_id,
    v_card.customer_id,
    v_card.id,
    'available',
    NOW() + make_interval(days => v_reward_expiry_days)
  )
  ON CONFLICT (source_punch_card_id) WHERE source_punch_card_id IS NOT NULL
  DO NOTHING
  RETURNING id INTO v_reward_id;

  IF v_reward_id IS NOT NULL THEN
    v_reward_created := TRUE;
  ELSE
    SELECT id INTO v_reward_id
    FROM public.promotion_rewards
    WHERE source_punch_card_id = v_card.id;
  END IF;

  SELECT id INTO v_next_card_id
  FROM public.punch_cards
  WHERE store_id = v_card.store_id
    AND promotion_id = v_card.promotion_id
    AND customer_id = v_card.customer_id
    AND status = 'active'
  ORDER BY created_at DESC
  LIMIT 1;

  IF v_next_card_id IS NULL THEN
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
      v_card.store_id,
      v_card.promotion_id,
      v_card.customer_id,
      v_carryover,
      v_next_target,
      'active',
      CASE WHEN v_carryover > 0 THEN NOW() ELSE NULL END
    )
    RETURNING id INTO v_next_card_id;
  END IF;

  v_actor_role := public.resolve_store_actor_role(v_card.store_id);

  INSERT INTO public.audit_logs (
    store_id,
    actor_user_id,
    actor_role,
    action,
    from_state,
    to_state,
    metadata
  )
  VALUES (
    v_card.store_id,
    auth.uid(),
    v_actor_role,
    'loyalty_reward_issued',
    'active',
    'completed',
    jsonb_build_object(
      'completed_card_id', v_card.id,
      'reward_id', v_reward_id,
      'next_card_id', v_next_card_id,
      'carryover_stamps', v_carryover,
      'expires_days', v_reward_expiry_days
    )
  );

  RETURN QUERY
  SELECT
    v_reward_id,
    v_reward_created,
    v_card.id,
    v_next_card_id,
    v_carryover;
END;
$$;

-- ----------------------------------------------------------------------------
-- 4. SELLADO EN MOSTRADOR (+1 SELLO CON LOCK, PROPIEDAD DE CLAVE Y CICLO ACTIVO)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.grant_pos_stamp_and_rollover(
  p_store_id UUID,
  p_customer_id UUID,
  p_idempotency_key TEXT,
  p_cooldown_minutes INTEGER DEFAULT 120,
  p_notes TEXT DEFAULT NULL
)
RETURNS TABLE (
  punch_card_id UUID,
  stamps_count INTEGER,
  target_stamps INTEGER,
  reward_id UUID,
  reward_issued BOOLEAN,
  idempotent_replay BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_store public.stores%ROWTYPE;
  v_promo public.promotions%ROWTYPE;
  v_card public.punch_cards%ROWTYPE;
  v_existing_ledger public.loyalty_ledger%ROWTYPE;
  v_last_pos_stamp TIMESTAMPTZ;
  v_reward_id UUID := NULL;
  v_reward_issued BOOLEAN := FALSE;
  v_clean_key TEXT;
  v_lock_key BIGINT;
  v_default_target INTEGER;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Autenticación requerida';
  END IF;

  IF NOT public.is_store_member(p_store_id) THEN
    RAISE EXCEPTION 'No tienes permisos sobre esta tienda';
  END IF;

  v_clean_key := btrim(COALESCE(p_idempotency_key, ''));
  IF v_clean_key = '' THEN
    RAISE EXCEPTION 'idempotency_key es obligatorio';
  END IF;

  SELECT * INTO v_store
  FROM public.stores
  WHERE id = p_store_id;

  IF NOT FOUND OR NOT v_store.loyalty_card_enabled THEN
    RAISE EXCEPTION 'La tarjeta digital no está activa en esta tienda';
  END IF;

  SELECT * INTO v_promo
  FROM public.promotions
  WHERE store_id = p_store_id
    AND type = 'punch_card'
    AND is_active = TRUE
  ORDER BY priority ASC, created_at ASC
  LIMIT 1;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No hay una promoción punch_card activa en esta tienda';
  END IF;

  v_default_target := GREATEST(1, COALESCE((v_promo.rules->>'stamps_required')::INTEGER, 6));

  v_lock_key := hashtextextended(
    p_store_id::TEXT || ':' || v_promo.id::TEXT || ':' || p_customer_id::TEXT,
    0
  );
  PERFORM pg_advisory_xact_lock(v_lock_key);

  -- Repetición idempotente con validación estricta de pertenencia
  SELECT * INTO v_existing_ledger
  FROM public.loyalty_ledger
  WHERE idempotency_key = v_clean_key;

  IF FOUND THEN
    IF v_existing_ledger.store_id <> p_store_id
       OR v_existing_ledger.customer_id <> p_customer_id
       OR v_existing_ledger.reason <> 'pos_stamp' THEN
      RAISE EXCEPTION 'Conflicto de idempotency_key: la clave ya pertenece a otra operación';
    END IF;

    -- Priorizar el ciclo activo actual; caer al asiento original solo si no hay active
    SELECT * INTO v_card
    FROM public.punch_cards
    WHERE store_id = p_store_id
      AND promotion_id = v_promo.id
      AND customer_id = p_customer_id
      AND status = 'active'
    ORDER BY created_at DESC
    LIMIT 1;

    IF NOT FOUND AND v_existing_ledger.punch_card_id IS NOT NULL THEN
      SELECT * INTO v_card
      FROM public.punch_cards
      WHERE id = v_existing_ledger.punch_card_id;
    END IF;

    RETURN QUERY
    SELECT
      v_card.id,
      COALESCE(v_card.stamps_count, 0),
      COALESCE(v_card.target_stamps, v_default_target),
      NULL::UUID,
      FALSE,
      TRUE;
    RETURN;
  END IF;

  SELECT * INTO v_card
  FROM public.punch_cards
  WHERE store_id = p_store_id
    AND promotion_id = v_promo.id
    AND customer_id = p_customer_id
    AND status IN ('active', 'frozen', 'expired')
  ORDER BY CASE status WHEN 'active' THEN 0 ELSE 1 END, created_at DESC
  LIMIT 1
  FOR UPDATE;

  IF FOUND AND v_card.status IN ('frozen', 'expired') THEN
    RAISE EXCEPTION 'La tarjeta del cliente no está activa (estado: %)', v_card.status;
  END IF;

  SELECT MAX(created_at) INTO v_last_pos_stamp
  FROM public.loyalty_ledger
  WHERE store_id = p_store_id
    AND customer_id = p_customer_id
    AND reason = 'pos_stamp';

  IF v_last_pos_stamp IS NOT NULL
     AND v_last_pos_stamp > NOW() - make_interval(mins => GREATEST(0, p_cooldown_minutes)) THEN
    RAISE EXCEPTION 'Este cliente ya recibió un sello en mostrador recientemente';
  END IF;

  IF v_card.id IS NULL THEN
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
      p_store_id,
      v_promo.id,
      p_customer_id,
      1,
      v_default_target,
      'active',
      NOW()
    )
    RETURNING * INTO v_card;
  ELSE
    UPDATE public.punch_cards
    SET
      stamps_count = stamps_count + 1,
      last_stamp_at = NOW()
    WHERE id = v_card.id
    RETURNING * INTO v_card;
  END IF;

  INSERT INTO public.loyalty_ledger (
    store_id,
    customer_id,
    punch_card_id,
    actor_user_id,
    delta_stamps,
    reason,
    idempotency_key,
    notes
  )
  VALUES (
    p_store_id,
    p_customer_id,
    v_card.id,
    auth.uid(),
    1,
    'pos_stamp',
    v_clean_key,
    COALESCE(NULLIF(btrim(COALESCE(p_notes, '')), ''), 'Sello asistido en mostrador')
  );

  IF v_card.stamps_count >= v_card.target_stamps THEN
    SELECT r.reward_id, r.reward_created, r.next_card_id
    INTO v_reward_id, v_reward_issued, v_card.id
    FROM public.issue_reward_and_rollover_card(v_card.id) AS r;

    SELECT * INTO v_card
    FROM public.punch_cards
    WHERE id = v_card.id;
  END IF;

  RETURN QUERY
  SELECT
    v_card.id,
    v_card.stamps_count,
    v_card.target_stamps,
    v_reward_id,
    v_reward_issued,
    FALSE;
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_store_actor_role(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.resolve_store_actor_role(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.issue_reward_and_rollover_card(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.issue_reward_and_rollover_card(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.grant_pos_stamp_and_rollover(UUID, UUID, TEXT, INTEGER, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.grant_pos_stamp_and_rollover(UUID, UUID, TEXT, INTEGER, TEXT) TO authenticated;

COMMIT;