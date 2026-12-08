-- Silver Sentinel (Dasaka) - forward migration v1.0.1. Idempotent: safe to re-run.
-- Apply after v1.0.0.sql.
--
-- Adds the functions the API calls for writes that must be atomic. The API reaches
-- the database through Supabase's REST interface, which has no multi-request
-- transactions or locks. No tables or columns change.
-- Business errors are raised as P0001 with the API operation code as the message.

BEGIN;

CREATE OR REPLACE FUNCTION public.ss_fail(code text) RETURNS void
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = code;
END $$;

-- Writes one audit entry. False means p_uuid was already used for this same
-- action: the request is a replay and must change nothing.
CREATE OR REPLACE FUNCTION public.ss_audit(
  p_actor uuid, p_action text, p_type text, p_entity uuid,
  p_detail jsonb DEFAULT NULL, p_uuid uuid DEFAULT NULL) RETURNS boolean
LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
  entry uuid := COALESCE(p_uuid, gen_random_uuid());
  n integer;
BEGIN
  INSERT INTO audit_log (uuid, actor_uuid, actor_role, action, entity_type, entity_uuid, detail)
  SELECT entry, p_actor, role, p_action, p_type, p_entity, p_detail
  FROM account WHERE uuid = p_actor
  ON CONFLICT (uuid) DO NOTHING;
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n = 1 THEN RETURN true; END IF;
  PERFORM 1 FROM audit_log WHERE uuid = entry AND actor_uuid = p_actor
    AND action = p_action AND entity_uuid IS NOT DISTINCT FROM p_entity;
  IF NOT FOUND THEN PERFORM ss_fail('CONFLICT'); END IF;
  RETURN false;
END $$;

-- Queue a report once per reason; a decided item is never reopened.
CREATE OR REPLACE FUNCTION public.ss_enqueue(p_report uuid, p_reason moderation_queue_reason)
RETURNS void LANGUAGE sql SET search_path = public AS $$
  INSERT INTO moderation_item (uuid, report_uuid, reason, due_at, created_at, updated_at)
  SELECT gen_random_uuid(), p_report, p_reason,
         CASE WHEN p_reason = 'flagged' THEN now() + interval '24 hours' END, now(), now()
  WHERE NOT EXISTS (SELECT 1 FROM moderation_item
                    WHERE report_uuid = p_report AND reason = p_reason AND archived_at IS NULL)
  ON CONFLICT DO NOTHING;
$$;

-- Refresh the current value that p_report belongs to.
--   * Each rider counts once (latest report or confirmation); weight 0 never counts.
--   * The highest sum of trust weights wins; a tie shows the most recent as 'low'.
--   * A fare becomes current only at medium confidence or higher, per fare class.
--   * An unexpired Administrator value overrides, unless it came from a retracted report.
-- p_retracted: p_report was hidden or edited.
CREATE OR REPLACE FUNCTION public.ss_recompute(p_report uuid, p_retracted boolean DEFAULT false)
RETURNS void LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
  r report;
  cur current_value;
  win record;
  span interval;
  from_retracted boolean;
  class_name text;
  v_regular numeric(8,2);
  v_discounted numeric(8,2);
  v_confidence confidence_level;
  v_score numeric;
  v_at timestamptz;
  v_source uuid;
  v_value text;
  v_bus_type uuid;
  found_any boolean := false;
BEGIN
  SELECT * INTO r FROM report WHERE uuid = p_report;
  IF NOT FOUND THEN RETURN; END IF;
  span := CASE r.type WHEN 'occupancy' THEN interval '15 minutes'
                      WHEN 'arrival' THEN interval '30 minutes'
                      ELSE interval '30 days' END;
  PERFORM pg_advisory_xact_lock(hashtextextended(concat_ws('|', 'value', r.type, r.route_uuid,
    CASE WHEN r.type = 'fare'
         THEN concat_ws('|', r.bus_type_uuid, r.fare_origin_stop_uuid, r.fare_destination_stop_uuid)
         ELSE r.stop_uuid::text END), 0));

  -- Bus type is part of a fare's key, but only a label on arrival and occupancy.
  SELECT * INTO cur FROM current_value c
  WHERE c.type = r.type AND c.route_uuid = r.route_uuid AND c.archived_at IS NULL
    AND CASE WHEN r.type = 'fare'
             THEN c.bus_type_uuid = r.bus_type_uuid
                  AND c.fare_origin_stop_uuid = r.fare_origin_stop_uuid
                  AND c.fare_destination_stop_uuid = r.fare_destination_stop_uuid
             ELSE c.stop_uuid = r.stop_uuid END
  ORDER BY c.last_reported_at DESC LIMIT 1 FOR UPDATE;

  from_retracted := p_retracted AND cur.source_report_uuid IS NOT DISTINCT FROM r.uuid
                    AND cur.uuid IS NOT NULL;
  IF cur.source = 'admin' AND cur.expires_at > now() AND NOT from_retracted THEN RETURN; END IF;

  FOREACH class_name IN ARRAY (CASE WHEN r.type = 'fare'
                                    THEN ARRAY['regular', 'discounted'] ELSE ARRAY[''] END)
  LOOP
    WITH peers AS (
      SELECT p.*, COALESCE(p.arrival_status::text, p.occupancy_level::text,
                           p.fare_amount::text) AS value
      FROM report p
      WHERE p.type = r.type AND p.route_uuid = r.route_uuid
        AND p.status = 'published' AND p.archived_at IS NULL
        AND CASE WHEN r.type = 'fare'
                 THEN p.bus_type_uuid = r.bus_type_uuid
                      AND p.fare_origin_stop_uuid = r.fare_origin_stop_uuid
                      AND p.fare_destination_stop_uuid = r.fare_destination_stop_uuid
                      AND p.fare_class::text = class_name
                 ELSE p.stop_uuid = r.stop_uuid END
    ), votes AS (
      SELECT p.account_uuid AS rider, p.value, p.reported_at AS voted_at, p.uuid AS report_uuid,
             p.bus_type_uuid,
             LEAST(p.trust_weight, a.trust_weight,
                   CASE WHEN p.location_verified THEN 3 ELSE 1 END) AS weight
      FROM peers p JOIN account a ON a.uuid = p.account_uuid
      WHERE p.reported_at > now() - span
      UNION ALL
      SELECT x.account_uuid, p.value, x.created_at, p.uuid, p.bus_type_uuid,
             LEAST(x.trust_weight, a.trust_weight)
      FROM report_response x
      JOIN peers p ON p.uuid = x.report_uuid
      JOIN account a ON a.uuid = x.account_uuid
      WHERE x.kind = 'confirm' AND x.archived_at IS NULL AND x.created_at > now() - span
    ), latest AS (
      SELECT DISTINCT ON (rider) * FROM votes ORDER BY rider, voted_at DESC
    ), grouped AS (
      SELECT value, sum(weight) AS score, max(voted_at) AS voted_at,
             (array_agg(report_uuid ORDER BY voted_at DESC))[1] AS report_uuid,
             (array_agg(bus_type_uuid ORDER BY voted_at DESC))[1] AS bus_type_uuid
      FROM latest WHERE weight > 0 GROUP BY value
    )
    SELECT g.*, (SELECT count(*) FROM grouped o WHERE o.score = g.score) > 1 AS tied
    INTO win FROM grouped g ORDER BY g.score DESC, g.voted_at DESC LIMIT 1;

    CONTINUE WHEN NOT FOUND;
    CONTINUE WHEN r.type = 'fare' AND (win.tied OR win.score < 2);

    IF class_name = 'regular' THEN v_regular := win.value::numeric; END IF;
    IF class_name = 'discounted' THEN v_discounted := win.value::numeric; END IF;
    -- The row shows the weakest confidence among the fare classes it carries.
    IF NOT found_any OR win.score < v_score THEN
      v_score := win.score;
      v_confidence := CASE WHEN win.tied THEN 'low' WHEN win.score >= 3 THEN 'high'
                           WHEN win.score >= 2 THEN 'medium' ELSE 'low' END;
    END IF;
    IF NOT found_any OR win.voted_at > v_at THEN
      v_at := win.voted_at;
      v_source := win.report_uuid;
    END IF;
    IF r.type <> 'fare' THEN
      v_value := win.value;
      v_bus_type := win.bus_type_uuid;
    END IF;
    found_any := true;
  END LOOP;

  IF NOT found_any THEN
    IF from_retracted OR (p_retracted AND r.type <> 'fare' AND cur.uuid IS NOT NULL) THEN
      UPDATE current_value SET archived_at = now(), updated_at = now() WHERE uuid = cur.uuid;
    END IF;
    RETURN;
  END IF;

  IF cur.uuid IS NULL THEN
    INSERT INTO current_value (uuid, type, route_uuid, stop_uuid, bus_type_uuid,
      fare_origin_stop_uuid, fare_destination_stop_uuid, last_reported_at, expires_at,
      created_at, updated_at)
    VALUES (gen_random_uuid(), r.type, r.route_uuid,
      CASE WHEN r.type <> 'fare' THEN r.stop_uuid END, r.bus_type_uuid,
      r.fare_origin_stop_uuid, r.fare_destination_stop_uuid, v_at, v_at + span, now(), now())
    RETURNING * INTO cur;
  END IF;

  UPDATE current_value SET
    arrival_status = CASE WHEN r.type = 'arrival' THEN v_value::arrival_status END,
    occupancy_level = CASE WHEN r.type = 'occupancy' THEN v_value::occupancy_level END,
    fare_regular_amount = CASE WHEN r.type = 'fare' THEN COALESCE(v_regular,
      CASE WHEN NOT from_retracted THEN cur.fare_regular_amount END) END,
    fare_discounted_amount = CASE WHEN r.type = 'fare' THEN COALESCE(v_discounted,
      CASE WHEN NOT from_retracted THEN cur.fare_discounted_amount END) END,
    bus_type_uuid = CASE WHEN r.type = 'fare' THEN r.bus_type_uuid ELSE v_bus_type END,
    confidence = v_confidence, confidence_score = v_score, source = 'crowd',
    source_report_uuid = v_source, last_reported_at = v_at, expires_at = v_at + span,
    updated_at = now()
  WHERE uuid = cur.uuid;
END $$;

-- p_report holds validated fields. Location was already checked by the API and
-- coordinates are never sent here.
CREATE OR REPLACE FUNCTION public.ss_submit_report(
  p_account uuid, p_report jsonb, p_verified boolean) RETURNS jsonb
LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  r report;
  old report;
  trust smallint;
  recent integer;
  today integer;
BEGIN
  r := jsonb_populate_record(NULL::report, p_report);
  PERFORM pg_advisory_xact_lock(hashtextextended('account|' || p_account, 0));

  SELECT * INTO old FROM report WHERE uuid = r.uuid;
  IF FOUND THEN
    IF old.account_uuid <> p_account OR (old.type, old.route_uuid) <> (r.type, r.route_uuid) THEN
      PERFORM ss_fail('CONFLICT');
    END IF;
    RETURN jsonb_build_object('result', 'ALREADY_DONE');
  END IF;

  SELECT count(*), count(*) FILTER (WHERE route_uuid = r.route_uuid AND type = r.type
                                    AND reported_at > now() - interval '5 minutes')
  INTO today, recent
  FROM report WHERE account_uuid = p_account AND reported_at > now() - interval '24 hours';
  IF recent > 0 THEN PERFORM ss_fail('RATE_LIMITED'); END IF;
  IF today >= 30 THEN PERFORM ss_fail('DAILY_LIMIT'); END IF;

  SELECT trust_weight INTO trust FROM account WHERE uuid = p_account;
  INSERT INTO report (uuid, type, route_uuid, stop_uuid, bus_type_uuid, account_uuid,
    arrival_status, occupancy_level, fare_origin_stop_uuid, fare_destination_stop_uuid,
    fare_amount, fare_class, location_verified, trust_weight, reported_at, created_by,
    created_at, updated_at)
  VALUES (r.uuid, r.type, r.route_uuid, r.stop_uuid, r.bus_type_uuid, p_account,
    r.arrival_status, r.occupancy_level, r.fare_origin_stop_uuid, r.fare_destination_stop_uuid,
    r.fare_amount, r.fare_class, p_verified,
    CASE WHEN p_verified THEN trust ELSE LEAST(trust, 1) END, now(), p_account, now(), now());

  IF trust = 0 THEN PERFORM ss_enqueue(r.uuid, 'low_trust'); END IF;
  PERFORM ss_recompute(r.uuid);
  RETURN jsonb_build_object('result', 'SAVED');
END $$;

CREATE OR REPLACE FUNCTION public.ss_respond(p_account uuid, p_report uuid, p_kind response_kind)
RETURNS jsonb LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  r report;
  mine response_kind[];
  trust smallint;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('report|' || p_report, 0));
  SELECT * INTO r FROM report WHERE uuid = p_report AND archived_at IS NULL;
  IF NOT FOUND THEN PERFORM ss_fail('NOT_FOUND'); END IF;
  SELECT COALESCE(array_agg(kind), '{}') INTO mine FROM report_response
  WHERE report_uuid = p_report AND account_uuid = p_account AND archived_at IS NULL;
  IF p_kind = ANY (mine) THEN RETURN jsonb_build_object('result', 'ALREADY_DONE'); END IF;
  IF r.status <> 'published' THEN PERFORM ss_fail('NOT_FOUND'); END IF;
  IF p_kind <> 'flag' THEN
    IF r.account_uuid = p_account THEN PERFORM ss_fail('OWN_REPORT'); END IF;
    IF mine && ARRAY['confirm', 'dispute']::response_kind[] THEN PERFORM ss_fail('CONFLICT'); END IF;
    IF r.reported_at < now() - (CASE r.type WHEN 'occupancy' THEN interval '15 minutes'
         WHEN 'arrival' THEN interval '30 minutes' ELSE interval '30 days' END) THEN
      PERFORM ss_fail('REPORT_STALE');
    END IF;
  END IF;

  SELECT trust_weight INTO trust FROM account WHERE uuid = p_account;
  INSERT INTO report_response (uuid, report_uuid, account_uuid, kind, trust_weight,
    created_by, created_at, updated_at)
  VALUES (gen_random_uuid(), p_report, p_account, p_kind, trust, p_account, now(), now());

  IF p_kind = 'flag' THEN
    PERFORM ss_enqueue(p_report, 'flagged');
  ELSIF p_kind = 'dispute' THEN
    IF (SELECT count(DISTINCT account_uuid) FROM report_response
        WHERE report_uuid = p_report AND kind = 'dispute' AND archived_at IS NULL) >= 2 THEN
      PERFORM ss_enqueue(p_report, 'disputed');
    END IF;
  ELSE
    -- A report's first confirmation counts toward its author's trust bonus.
    IF trust > 0 AND r.location_verified AND
       (SELECT count(*) FROM report_response
        WHERE report_uuid = p_report AND kind = 'confirm' AND archived_at IS NULL) = 1 THEN
      UPDATE account SET confirmed_report_count = confirmed_report_count + 1,
        trust_weight = CASE WHEN (confirmed_report_count + 1) % 5 = 0
                             AND trust_weight BETWEEN 1 AND 2
                            THEN trust_weight + 1 ELSE trust_weight END,
        updated_at = now()
      WHERE uuid = r.account_uuid;
    END IF;
    PERFORM ss_recompute(p_report);
  END IF;
  RETURN jsonb_build_object('result', 'SAVED');
END $$;

CREATE OR REPLACE FUNCTION public.ss_moderate(
  p_actor uuid, p_item uuid, p_action_uuid uuid, p_decision moderation_decision,
  p_change jsonb DEFAULT '{}') RETURNS jsonb
LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  item moderation_item;
  r report;
  n integer;
BEGIN
  SELECT * INTO item FROM moderation_item WHERE uuid = p_item AND archived_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN PERFORM ss_fail('NOT_FOUND'); END IF;
  IF item.decision <> 'pending' THEN
    IF item.decision = p_decision THEN RETURN jsonb_build_object('result', 'ALREADY_DONE'); END IF;
    PERFORM ss_fail('CONFLICT');
  END IF;
  SELECT * INTO r FROM report WHERE uuid = item.report_uuid FOR UPDATE;
  IF NOT FOUND THEN PERFORM ss_fail('NOT_FOUND'); END IF;

  IF NOT ss_audit(p_actor, 'report.' || p_decision, 'report', r.uuid,
       jsonb_build_object('before', jsonb_build_object('arrival_status', r.arrival_status,
         'occupancy_level', r.occupancy_level, 'fare_amount', r.fare_amount), 'after', p_change),
       p_action_uuid) THEN
    RETURN jsonb_build_object('result', 'ALREADY_DONE');
  END IF;

  IF p_decision = 'edited' THEN
    UPDATE report SET
      arrival_status = COALESCE((p_change->>'arrival_status')::arrival_status, arrival_status),
      occupancy_level = COALESCE((p_change->>'occupancy_level')::occupancy_level, occupancy_level),
      fare_amount = COALESCE((p_change->>'fare_amount')::numeric, fare_amount),
      updated_at = now()
    WHERE uuid = r.uuid;
    PERFORM ss_recompute(r.uuid, true);
  ELSIF p_decision = 'hidden' AND r.status = 'published' THEN
    UPDATE report SET status = 'hidden', hidden_at = now(), updated_at = now() WHERE uuid = r.uuid;
    -- A hidden report zeroes trust; three in 30 days suspend the contributor.
    UPDATE account SET trust_weight = 0, updated_at = now() WHERE uuid = r.account_uuid;
    IF (SELECT count(*) FROM report WHERE account_uuid = r.account_uuid AND status = 'hidden'
        AND hidden_at > now() - interval '30 days') >= 3 THEN
      UPDATE account SET status = 'suspended', suspended_at = now(), updated_at = now(),
        suspension_reason = 'Several of your reports were hidden. A moderator will review your account.'
      WHERE uuid = r.account_uuid AND status = 'active' AND role = 'contributor';
      GET DIAGNOSTICS n = ROW_COUNT;
      IF n = 1 THEN
        PERFORM ss_audit(p_actor, 'account.auto_suspend', 'account', r.account_uuid);
      END IF;
    END IF;
    PERFORM ss_recompute(r.uuid, true);
  END IF;

  -- Hiding settles every open reason for the report; other decisions settle one.
  UPDATE moderation_item SET decision = p_decision, decided_by = p_actor, decided_at = now(),
    updated_at = now()
  WHERE decision = 'pending'
    AND CASE WHEN p_decision = 'hidden' THEN report_uuid = r.uuid ELSE uuid = p_item END;
  RETURN jsonb_build_object('result', 'SAVED');
END $$;

CREATE OR REPLACE FUNCTION public.ss_set_status(
  p_actor uuid, p_target uuid, p_action_uuid uuid, p_status account_status,
  p_reason text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  a account;
BEGIN
  SELECT * INTO a FROM account WHERE uuid = p_target AND archived_at IS NULL FOR UPDATE;
  IF NOT FOUND THEN PERFORM ss_fail('NOT_FOUND'); END IF;
  IF a.role <> 'contributor' THEN PERFORM ss_fail('FORBIDDEN'); END IF;
  IF a.status = p_status THEN RETURN jsonb_build_object('result', 'ALREADY_DONE'); END IF;
  IF NOT ss_audit(p_actor,
       CASE WHEN p_status = 'suspended' THEN 'account.suspend' ELSE 'account.reinstate' END,
       'account', p_target, jsonb_build_object('reason', p_reason), p_action_uuid) THEN
    RETURN jsonb_build_object('result', 'ALREADY_DONE');
  END IF;
  UPDATE account SET status = p_status, suspension_reason = p_reason,
    suspended_at = CASE WHEN p_status = 'suspended' THEN now() END,
    trust_weight = CASE WHEN p_status = 'active' THEN GREATEST(trust_weight, 1)
                        ELSE trust_weight END,
    updated_at = now()
  WHERE uuid = p_target;
  RETURN jsonb_build_object('result', 'SAVED');
END $$;

CREATE OR REPLACE FUNCTION public.ss_confirm_fare(p_actor uuid, p_report uuid, p_action_uuid uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  r report;
  target uuid;
BEGIN
  SELECT * INTO r FROM report WHERE uuid = p_report AND type = 'fare'
    AND status = 'published' AND archived_at IS NULL;
  IF NOT FOUND THEN PERFORM ss_fail('NOT_FOUND'); END IF;
  IF NOT ss_audit(p_actor, 'fare.confirm', 'report', p_report, NULL, p_action_uuid) THEN
    RETURN jsonb_build_object('result', 'ALREADY_DONE');
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(concat_ws('|', 'value', r.type, r.route_uuid,
    concat_ws('|', r.bus_type_uuid, r.fare_origin_stop_uuid, r.fare_destination_stop_uuid)), 0));
  SELECT uuid INTO target FROM current_value WHERE type = 'fare' AND route_uuid = r.route_uuid
    AND bus_type_uuid = r.bus_type_uuid AND fare_origin_stop_uuid = r.fare_origin_stop_uuid
    AND fare_destination_stop_uuid = r.fare_destination_stop_uuid AND archived_at IS NULL
  FOR UPDATE;
  IF target IS NULL THEN
    target := gen_random_uuid();
    INSERT INTO current_value (uuid, type, route_uuid, bus_type_uuid, fare_origin_stop_uuid,
      fare_destination_stop_uuid, last_reported_at, expires_at, created_by, created_at)
    VALUES (target, 'fare', r.route_uuid, r.bus_type_uuid, r.fare_origin_stop_uuid,
      r.fare_destination_stop_uuid, now(), now(), p_actor, now());
  END IF;
  UPDATE current_value SET
    fare_regular_amount = CASE WHEN r.fare_class = 'regular' THEN r.fare_amount
                               ELSE fare_regular_amount END,
    fare_discounted_amount = CASE WHEN r.fare_class = 'discounted' THEN r.fare_amount
                                  ELSE fare_discounted_amount END,
    confidence = 'high', confidence_score = 3, source = 'admin', source_report_uuid = r.uuid,
    last_reported_at = now(), expires_at = now() + interval '30 days', updated_at = now()
  WHERE uuid = target;
  RETURN jsonb_build_object('result', 'SAVED');
END $$;

-- Batch upsert with last-write-wins (db-design-choices.md section 6). One statement,
-- so a repeated batch writes nothing. p_rows already carries created_by from the API.
CREATE OR REPLACE FUNCTION public.ss_admin_write(p_actor uuid, p_table text, p_rows jsonb)
RETURNS jsonb LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  cols text;
  updates text;
  written uuid[];
BEGIN
  IF p_table NOT IN ('bus_type', 'route', 'stop', 'route_stop', 'baseline_schedule',
                     'baseline_fare', 'app_setting') THEN
    PERFORM ss_fail('NOT_FOUND');
  END IF;
  SELECT string_agg(quote_ident(k), ', '),
         string_agg(format('%I = EXCLUDED.%I', k, k), ', ')
           FILTER (WHERE k NOT IN ('uuid', 'created_by', 'created_at'))
  INTO cols, updates FROM jsonb_object_keys(p_rows->0) AS k;
  EXECUTE format(
    'WITH w AS (INSERT INTO public.%1$I AS t (%2$s)
       SELECT %2$s FROM jsonb_populate_recordset(NULL::public.%1$I, $1)
       ON CONFLICT (uuid) DO UPDATE SET %3$s
       WHERE COALESCE(t.updated_at, ''-infinity'') < EXCLUDED.updated_at
          OR (EXCLUDED.archived_at IS NOT NULL AND t.archived_at IS NULL
              AND COALESCE(t.updated_at, ''-infinity'') <= EXCLUDED.updated_at)
       RETURNING t.uuid)
     SELECT array_agg(uuid) FROM w', p_table, cols, updates)
  INTO written USING p_rows;
  IF written IS NOT NULL THEN
    PERFORM ss_audit(p_actor, p_table || '.write', p_table, NULL,
                     jsonb_build_object('uuids', written));
  END IF;
  RETURN jsonb_build_object('written', COALESCE(cardinality(written), 0));
END $$;

CREATE OR REPLACE FUNCTION public.ss_fresh_route_share() RETURNS numeric
LANGUAGE sql STABLE SET search_path = public AS $$
  SELECT round(avg((EXISTS (SELECT 1 FROM report p WHERE p.route_uuid = r.uuid
           AND p.status = 'published' AND p.reported_at > now() - interval '30 minutes'))::int), 4)
  FROM route r WHERE r.is_active AND r.archived_at IS NULL;
$$;

-- Daily job: keep aggregates (UTC days), then purge in small batches.
CREATE OR REPLACE FUNCTION public.ss_retention() RETURNS jsonb
LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  aggregated integer;
  n_reports integer;
  n_audit integer;
  n_accounts integer := 0;
  ids uuid[];
BEGIN
  WITH base AS (
    SELECT (r.reported_at AT TIME ZONE 'UTC')::date AS day, r.route_uuid, r.account_uuid,
           (r.status = 'hidden')::int AS hidden,
           (EXISTS (SELECT 1 FROM report_response x WHERE x.report_uuid = r.uuid
                    AND x.kind = 'confirm' AND x.archived_at IS NULL))::int AS confirmed
    FROM report r
    WHERE (r.reported_at AT TIME ZONE 'UTC')::date
          BETWEEN (now() AT TIME ZONE 'UTC')::date - 7 AND (now() AT TIME ZONE 'UTC')::date - 1
  ), grouped AS (
    SELECT day, route_uuid, count(*) AS n, count(DISTINCT account_uuid) AS riders,
           avg(hidden) AS hidden_rate, avg(confirmed) AS confirm_rate
    FROM base GROUP BY GROUPING SETS ((day, route_uuid), (day))
  )
  INSERT INTO analytics_daily (uuid, day, route_uuid, metric, value, report_count)
  SELECT gen_random_uuid(), g.day, g.route_uuid, m.metric, m.value, g.n
  FROM grouped g CROSS JOIN LATERAL (VALUES
    ('reports', g.n::numeric), ('daily_active_users', g.riders::numeric),
    ('hidden_report_rate', g.hidden_rate), ('confirmation_rate', g.confirm_rate)
  ) AS m(metric, value)
  ON CONFLICT DO NOTHING;
  GET DIAGNOSTICS aggregated = ROW_COUNT;

  SELECT array_agg(uuid) INTO ids FROM (SELECT uuid FROM report
    WHERE reported_at < now() - interval '90 days' LIMIT 500) old;
  DELETE FROM report_response WHERE report_uuid = ANY (ids);
  DELETE FROM moderation_item WHERE report_uuid = ANY (ids);
  DELETE FROM report WHERE uuid = ANY (ids);
  GET DIAGNOSTICS n_reports = ROW_COUNT;

  DELETE FROM audit_log WHERE id IN (SELECT id FROM audit_log
    WHERE created_at < now() - interval '1 year' LIMIT 500);
  GET DIAGNOSTICS n_audit = ROW_COUNT;

  SELECT array_agg(uuid) INTO ids FROM (SELECT uuid FROM account
    WHERE deletion_requested_at IS NOT NULL ORDER BY deletion_requested_at LIMIT 20) gone;
  IF ids IS NOT NULL THEN
    DELETE FROM report_response WHERE account_uuid = ANY (ids)
      OR report_uuid IN (SELECT uuid FROM report WHERE account_uuid = ANY (ids));
    DELETE FROM moderation_item
      WHERE report_uuid IN (SELECT uuid FROM report WHERE account_uuid = ANY (ids));
    DELETE FROM report WHERE account_uuid = ANY (ids);
    DELETE FROM favorite WHERE account_uuid = ANY (ids);
    DELETE FROM account WHERE uuid = ANY (ids);
    GET DIAGNOSTICS n_accounts = ROW_COUNT;
  END IF;

  RETURN jsonb_build_object('aggregated', aggregated, 'reports', n_reports,
                            'audit_entries', n_audit, 'accounts', n_accounts);
END $$;

-- Functions in public are callable over the REST API: allow the server key only.
DO $$
DECLARE f regprocedure;
BEGIN
  FOR f IN SELECT p.oid::regprocedure FROM pg_proc p
           WHERE p.pronamespace = 'public'::regnamespace AND p.proname LIKE 'ss\_%'
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', f);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', f);
  END LOOP;
END $$;

INSERT INTO public.schema_version (version, kind) VALUES ('v1.0.1', 'migration')
ON CONFLICT (version) DO NOTHING;

COMMIT;
