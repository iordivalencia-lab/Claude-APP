DO $migration$
DECLARE
  v_definition text;
BEGIN
  v_definition := pg_get_functiondef('public.cancel_order_with_side_effects(uuid,text,text)'::regprocedure);
  IF position('IF NOT public.is_store_member(v_order.store_id) THEN' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Expected authorization guard not found in cancel_order_with_side_effects';
  END IF;
  EXECUTE replace(v_definition,
    'IF NOT public.is_store_member(v_order.store_id) THEN',
    'IF NOT public.has_store_permission(v_order.store_id, ''orders.manage'') THEN');

  v_definition := pg_get_functiondef('public.complete_order_and_stamp(uuid)'::regprocedure);
  IF position('IF NOT public.is_store_member(v_order.store_id) THEN' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Expected authorization guard not found in complete_order_and_stamp';
  END IF;
  EXECUTE replace(v_definition,
    'IF NOT public.is_store_member(v_order.store_id) THEN',
    'IF NOT public.has_store_permission(v_order.store_id, ''orders.manage'') THEN');

  v_definition := pg_get_functiondef('public.confirm_order_and_queue_pos(uuid)'::regprocedure);
  IF position('IF NOT public.is_store_member(v_order.store_id) THEN' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Expected authorization guard not found in confirm_order_and_queue_pos';
  END IF;
  EXECUTE replace(v_definition,
    'IF NOT public.is_store_member(v_order.store_id) THEN',
    'IF NOT public.has_store_permission(v_order.store_id, ''orders.manage'') THEN');

  v_definition := pg_get_functiondef('public.grant_pos_stamp_and_rollover(uuid,uuid,text,integer,text)'::regprocedure);
  IF position('IF NOT public.is_store_member(p_store_id) THEN' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Expected authorization guard not found in grant_pos_stamp_and_rollover';
  END IF;
  EXECUTE replace(v_definition,
    'IF NOT public.is_store_member(p_store_id) THEN',
    'IF NOT public.has_store_permission(p_store_id, ''loyalty.manage'') THEN');

  v_definition := pg_get_functiondef('public.issue_reward_and_rollover_card(uuid)'::regprocedure);
  IF position('IF NOT public.is_store_member(v_card.store_id) THEN' IN v_definition) = 0 THEN
    RAISE EXCEPTION 'Expected authorization guard not found in issue_reward_and_rollover_card';
  END IF;
  EXECUTE replace(v_definition,
    'IF NOT public.is_store_member(v_card.store_id) THEN',
    'IF NOT public.has_store_permission(v_card.store_id, ''loyalty.manage'') THEN');
END;
$migration$;