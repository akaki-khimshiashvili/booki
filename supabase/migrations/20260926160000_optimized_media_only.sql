-- Every photo is now checked, cropped and converted to WebP in the browser
-- before it's uploaded (booki-partner / booki-admin: src/lib/image-optimizer.ts,
-- src/components/image-cropper.tsx). This makes the bucket enforce the same
-- rule, so nothing unoptimized can get in from anywhere -- an old dashboard
-- tab, a script, or a future upload screen that forgets the optimizer:
--   * only WebP, plus JPEG for browsers that can't encode WebP (older
--     Safari) -- both decode natively in the Booki app on Android and iOS;
--   * at most 2 MB per file (optimized photos land around 100-500 KB).
-- Existing files are untouched; limits apply to new uploads only.

update storage.buckets
set allowed_mime_types = array['image/webp', 'image/jpeg'],
    file_size_limit = 2 * 1024 * 1024
where id = 'venue-media';

-- 83 media rows seeded on 2026-08-05 point at venues/<slug>/interior_1.webp
-- files that were never uploaded, so the Booki app requested a missing
-- image for every one of them. None was a cover photo. Removing the dead
-- rows (backed up in supabase/backups/2026-09-26_media_rows_missing_files.json).
delete from public.media m
where not exists (
  select 1 from storage.objects o
  where o.bucket_id = 'venue-media' and o.name = m.storage_path
);
