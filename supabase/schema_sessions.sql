BEGIN;

CREATE TABLE public.monitoring_sessions (
    id UUID PRIMARY KEY,
    user_id UUID NOT NULL
        REFERENCES auth.users(id)
        ON DELETE CASCADE,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ NOT NULL,
    duration_seconds INTEGER NOT NULL DEFAULT 0
        CHECK (duration_seconds >= 0),
    paused_seconds INTEGER NOT NULL DEFAULT 0
        CHECK (paused_seconds >= 0),
    status TEXT NOT NULL
        CHECK (status IN ('completed', 'interrupted')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.session_pauses (
    id UUID PRIMARY KEY,
    session_id UUID NOT NULL
        REFERENCES public.monitoring_sessions(id)
        ON DELETE CASCADE,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX idx_monitoring_sessions_user_started
ON public.monitoring_sessions(user_id, started_at DESC);

CREATE INDEX idx_session_pauses_session
ON public.session_pauses(session_id);

ALTER TABLE public.monitoring_sessions
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.session_pauses
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    public.monitoring_sessions,
    public.session_pauses
FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE
    public.monitoring_sessions,
    public.session_pauses
TO authenticated;

CREATE POLICY "sessions_select_own"
ON public.monitoring_sessions
FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = user_id);

CREATE POLICY "sessions_insert_own"
ON public.monitoring_sessions
FOR INSERT TO authenticated
WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "sessions_update_own"
ON public.monitoring_sessions
FOR UPDATE TO authenticated
USING ((SELECT auth.uid()) = user_id)
WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY "pauses_select_own"
ON public.session_pauses
FOR SELECT TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.monitoring_sessions AS s
        WHERE s.id = session_pauses.session_id
        AND s.user_id = (SELECT auth.uid())
    )
);

CREATE POLICY "pauses_insert_own"
ON public.session_pauses
FOR INSERT TO authenticated
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM public.monitoring_sessions AS s
        WHERE s.id = session_pauses.session_id
        AND s.user_id = (SELECT auth.uid())
    )
);

CREATE POLICY "pauses_update_own"
ON public.session_pauses
FOR UPDATE TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.monitoring_sessions AS s
        WHERE s.id = session_pauses.session_id
        AND s.user_id = (SELECT auth.uid())
    )
)
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM public.monitoring_sessions AS s
        WHERE s.id = session_pauses.session_id
        AND s.user_id = (SELECT auth.uid())
    )
);

COMMIT;
