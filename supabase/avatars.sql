BEGIN;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('avatars', 'avatars', false, 5242880, ARRAY['image/png'])
ON CONFLICT (id) DO UPDATE SET public = false,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Restrict even if another bucket has a broad permissive policy.
DROP POLICY IF EXISTS postureflow_avatar_boundary ON storage.objects;
CREATE POLICY postureflow_avatar_boundary ON storage.objects AS RESTRICTIVE
FOR ALL TO PUBLIC
USING (bucket_id <> 'avatars' OR
       ((SELECT auth.role()) = 'authenticated' AND
        (storage.foldername(name))[1] = (SELECT auth.uid())::text))
WITH CHECK (bucket_id <> 'avatars' OR
            ((SELECT auth.role()) = 'authenticated' AND
             (storage.foldername(name))[1] = (SELECT auth.uid())::text));

DROP POLICY IF EXISTS postureflow_avatar_owner ON storage.objects;
CREATE POLICY postureflow_avatar_owner ON storage.objects
FOR ALL TO authenticated
USING (bucket_id = 'avatars' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text)
WITH CHECK (bucket_id = 'avatars' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

COMMIT;
