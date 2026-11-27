BEGIN;
GRANT DELETE ON TABLE public.monitoring_sessions TO authenticated;
CREATE POLICY "sessions_delete_own"
ON public.monitoring_sessions
FOR DELETE TO authenticated
USING ((SELECT auth.uid()) = user_id);
COMMIT;
