-- Daily free AI quota (10 chat requests per user per UTC day).
-- Run in the Supabase SQL editor together with deploying the new
-- `ai-assistant-v2` edge function (the function calls the RPCs below).

-- 1. Replace the old payment-era columns.
ALTER TABLE public.users
  DROP COLUMN IF EXISTS free_ai_requests_used,
  DROP COLUMN IF EXISTS pro_ai_requests_used_today,
  DROP COLUMN IF EXISTS pro_ai_last_reset_date,
  DROP COLUMN IF EXISTS extra_ai_boosts_available,
  ADD COLUMN IF NOT EXISTS free_ai_requests_used_today integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS free_ai_last_reset_date date NOT NULL DEFAULT CURRENT_DATE;

-- 2. Stop clients from editing the counters. The "own row" UPDATE policy
--    would otherwise let a user reset their own count. service_role (the
--    edge function) bypasses these grants.
REVOKE UPDATE ON public.users FROM anon, authenticated;
GRANT UPDATE (user_id, email, username, avatar_url, auth_provider,
              updated_at, is_google_drive_connected)
  ON public.users TO authenticated;

-- 3. Atomic check + increment with lazy daily reset (UTC).
--    Returns the new count, or -1 when the limit is reached (or no row).
CREATE OR REPLACE FUNCTION public.consume_ai_request(p_user_id uuid, p_limit int)
RETURNS int LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_today date := (now() AT TIME ZONE 'utc')::date;
  v_used int;
BEGIN
  UPDATE public.users
     SET free_ai_requests_used_today =
           CASE WHEN free_ai_last_reset_date <> v_today
                THEN 1 ELSE free_ai_requests_used_today + 1 END,
         free_ai_last_reset_date = v_today
   WHERE user_id = p_user_id
     AND (free_ai_last_reset_date <> v_today
          OR free_ai_requests_used_today < p_limit)
  RETURNING free_ai_requests_used_today INTO v_used;
  RETURN COALESCE(v_used, -1);
END $$;

-- 4. Give back one request (today's count only) when the AI sent nothing.
CREATE OR REPLACE FUNCTION public.refund_ai_request(p_user_id uuid)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  UPDATE public.users
     SET free_ai_requests_used_today = GREATEST(free_ai_requests_used_today - 1, 0)
   WHERE user_id = p_user_id
     AND free_ai_last_reset_date = (now() AT TIME ZONE 'utc')::date;
$$;

-- 5. Only the edge function (service_role) may call these.
REVOKE EXECUTE ON FUNCTION public.consume_ai_request(uuid, int) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.refund_ai_request(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.consume_ai_request(uuid, int) TO service_role;
GRANT EXECUTE ON FUNCTION public.refund_ai_request(uuid) TO service_role;
