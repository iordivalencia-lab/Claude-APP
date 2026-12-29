
BEGIN;

REVOKE EXECUTE ON FUNCTION public.cancel_order_with_side_effects(uuid, text, text) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.complete_order_and_stamp(uuid) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.confirm_order_and_queue_pos(uuid) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.grant_pos_stamp_and_rollover(uuid, uuid, text, integer, text) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.issue_reward_and_rollover_card(uuid) FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.has_store_permission(uuid, text) FROM anon, PUBLIC;

GRANT EXECUTE ON FUNCTION public.cancel_order_with_side_effects(uuid, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.complete_order_and_stamp(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.confirm_order_and_queue_pos(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.grant_pos_stamp_and_rollover(uuid, uuid, text, integer, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.issue_reward_and_rollover_card(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.has_store_permission(uuid, text) TO authenticated;

ALTER FUNCTION public.enforce_order_state_machine() SET search_path = '';
ALTER FUNCTION public.set_updated_at() SET search_path = '';

COMMIT;
