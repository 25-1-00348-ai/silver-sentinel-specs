-- Hide the dummy data from dummy-routes.sql. Rows are archived (soft delete),
-- not deleted, so clients that already synced them learn of the removal.
-- Running dummy-routes.sql again does NOT bring archived rows back.

BEGIN;

UPDATE public.baseline_fare SET archived_at = now(), updated_at = now()
WHERE archived_at IS NULL AND route_uuid IN
  ('d0000000-0000-4000-8000-000000000101', 'd0000000-0000-4000-8000-000000000102');

UPDATE public.baseline_schedule SET archived_at = now(), updated_at = now()
WHERE archived_at IS NULL AND route_uuid IN
  ('d0000000-0000-4000-8000-000000000101', 'd0000000-0000-4000-8000-000000000102');

UPDATE public.route_stop SET archived_at = now(), updated_at = now()
WHERE archived_at IS NULL AND route_uuid IN
  ('d0000000-0000-4000-8000-000000000101', 'd0000000-0000-4000-8000-000000000102');

UPDATE public.route SET archived_at = now(), updated_at = now()
WHERE archived_at IS NULL AND uuid IN
  ('d0000000-0000-4000-8000-000000000101', 'd0000000-0000-4000-8000-000000000102');

UPDATE public.stop SET archived_at = now(), updated_at = now()
WHERE archived_at IS NULL AND uuid IN
  ('d0000000-0000-4000-8000-000000000201', 'd0000000-0000-4000-8000-000000000202',
   'd0000000-0000-4000-8000-000000000203', 'd0000000-0000-4000-8000-000000000204');

UPDATE public.bus_type SET archived_at = now(), updated_at = now()
WHERE archived_at IS NULL AND uuid IN
  ('d0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000002');

COMMIT;
