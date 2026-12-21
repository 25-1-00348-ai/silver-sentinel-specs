-- DUMMY DATA for development only. Not real transit information.
-- Coordinates are approximate; times and fares are invented.
-- Needs v1.0.0 to v1.0.2. Safe to run twice (rows have fixed uuids).
-- Remove with dummy-routes-remove.sql.

BEGIN;

INSERT INTO public.bus_type (uuid, name, rank, created_at, updated_at) VALUES
  ('d0000000-0000-4000-8000-000000000001', 'Ordinary',        1, now(), now()),
  ('d0000000-0000-4000-8000-000000000002', 'Air-conditioned', 2, now(), now())
ON CONFLICT (uuid) DO NOTHING;

INSERT INTO public.route
  (uuid, code, name, origin_name, destination_name, rank, created_at, updated_at) VALUES
  ('d0000000-0000-4000-8000-000000000101', 'DUMMY-OB', 'Ormoc to Baybay (dummy)',
   'Ormoc', 'Baybay', 1, now(), now()),
  ('d0000000-0000-4000-8000-000000000102', 'DUMMY-BO', 'Baybay to Ormoc (dummy)',
   'Baybay', 'Ormoc', 2, now(), now())
ON CONFLICT (uuid) DO NOTHING;

INSERT INTO public.stop (uuid, name, latitude, longitude, created_at, updated_at) VALUES
  ('d0000000-0000-4000-8000-000000000201', 'Ormoc Terminal (dummy)',  11.0060, 124.6075, now(), now()),
  ('d0000000-0000-4000-8000-000000000202', 'Albuera (dummy)',         10.9190, 124.6920, now(), now()),
  ('d0000000-0000-4000-8000-000000000203', 'VSU Main Gate (dummy)',   10.7450, 124.7930, now(), now()),
  ('d0000000-0000-4000-8000-000000000204', 'Baybay Terminal (dummy)', 10.6780, 124.8000, now(), now())
ON CONFLICT (uuid) DO NOTHING;

-- The same four stops, in opposite order for each direction.
INSERT INTO public.route_stop (uuid, route_uuid, stop_uuid, rank, created_at, updated_at)
SELECT ('d0000000-0000-4000-8000-000000000' || v.n)::uuid,
       ('d0000000-0000-4000-8000-000000000' || v.route)::uuid,
       ('d0000000-0000-4000-8000-000000000' || v.stop)::uuid,
       v.rank, now(), now()
FROM (VALUES
  ('301', '101', '201', 1), ('302', '101', '202', 2),
  ('303', '101', '203', 3), ('304', '101', '204', 4),
  ('305', '102', '204', 1), ('306', '102', '203', 2),
  ('307', '102', '202', 3), ('308', '102', '201', 4)
) AS v(n, route, stop, rank)
ON CONFLICT (uuid) DO NOTHING;

-- Departures from each route's origin (stop_uuid NULL), for all bus types.
INSERT INTO public.baseline_schedule
  (uuid, route_uuid, day_type, departure_time, created_at, updated_at)
SELECT md5('dummy-schedule|' || r.route || '|' || d.day || '|' || t.departs)::uuid,
       ('d0000000-0000-4000-8000-000000000' || r.route)::uuid,
       d.day::public.day_type, t.departs::time, now(), now()
FROM (VALUES ('101'), ('102')) AS r(route)
CROSS JOIN (VALUES ('weekday'), ('saturday'), ('sunday_holiday')) AS d(day)
CROSS JOIN (VALUES ('06:00'), ('08:00'), ('10:00'), ('12:00'),
                   ('14:00'), ('16:00'), ('18:00')) AS t(departs)
ON CONFLICT (uuid) DO NOTHING;

-- Fares for every forward stop pair. Invented formula: 15 + 2 per km for
-- Ordinary, 25% more for Air-conditioned, 20% off when discounted.
WITH km(stop_uuid, km) AS (VALUES
  ('d0000000-0000-4000-8000-000000000201'::uuid,  0),
  ('d0000000-0000-4000-8000-000000000202'::uuid, 12),
  ('d0000000-0000-4000-8000-000000000203'::uuid, 38),
  ('d0000000-0000-4000-8000-000000000204'::uuid, 47)
),
bus(bus_type_uuid, factor) AS (VALUES
  ('d0000000-0000-4000-8000-000000000001'::uuid, 1.00),
  ('d0000000-0000-4000-8000-000000000002'::uuid, 1.25)
),
pair AS (
  SELECT o.route_uuid, o.stop_uuid AS origin, d.stop_uuid AS destination,
         bus.bus_type_uuid,
         round((15 + 2 * abs(kd.km - ko.km)) * bus.factor) AS fare
  FROM public.route_stop o
  JOIN public.route_stop d ON d.route_uuid = o.route_uuid AND d.rank > o.rank
  JOIN km ko ON ko.stop_uuid = o.stop_uuid
  JOIN km kd ON kd.stop_uuid = d.stop_uuid
  CROSS JOIN bus
  WHERE o.route_uuid IN ('d0000000-0000-4000-8000-000000000101',
                         'd0000000-0000-4000-8000-000000000102')
    AND o.archived_at IS NULL AND d.archived_at IS NULL
)
INSERT INTO public.baseline_fare
  (uuid, route_uuid, bus_type_uuid, origin_stop_uuid, destination_stop_uuid,
   regular_amount, discounted_amount, created_at, updated_at)
SELECT md5('dummy-fare|' || route_uuid || '|' || bus_type_uuid || '|' || origin
           || '|' || destination)::uuid,
       route_uuid, bus_type_uuid, origin, destination,
       fare, round(fare * 0.8, 2), now(), now()
FROM pair
ON CONFLICT (uuid) DO NOTHING;

COMMIT;
