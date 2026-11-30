-- Silver Sentinel (Dasaka) - forward migration v1.0.2. Idempotent: safe to re-run.
-- Apply after v1.0.1.sql. Additive only.
--
--   * server_updated_at: stamped by the server on every write. "Changes since" pulls
--     use it, because updated_at is set by clients and can arrive late.
--   * ss_sync_push: last-write-wins batch upsert that answers per row.

BEGIN;

CREATE OR REPLACE FUNCTION public.ss_touch() RETURNS trigger
LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  NEW.server_updated_at := clock_timestamp();
  RETURN NEW;
END $$;

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'account','bus_type','route','stop','route_stop','baseline_schedule','baseline_fare',
    'report','report_response','current_value','moderation_item','favorite','audit_log',
    'app_setting','analytics_daily']
  LOOP
    EXECUTE format('ALTER TABLE public.%I ADD COLUMN IF NOT EXISTS server_updated_at '
                   'timestamptz NOT NULL DEFAULT now()', t);
    EXECUTE format('CREATE INDEX IF NOT EXISTS %I ON public.%I (server_updated_at, uuid)',
                   'idx_' || t || '_changes', t);
    EXECUTE format('DROP TRIGGER IF EXISTS ss_touch ON public.%I', t);
    EXECUTE format('CREATE TRIGGER ss_touch BEFORE INSERT OR UPDATE ON public.%I '
                   'FOR EACH ROW EXECUTE FUNCTION public.ss_touch()', t);
  END LOOP;
END $$;

-- p_rows: validated rows holding only allowed columns plus server-stamped ones.
-- p_owner: the column that must equal p_actor (rider-owned tables), or NULL for
-- staff tables. Returns [{uuid, status, row?}] in input order; one bad row never
-- fails the others.
CREATE OR REPLACE FUNCTION public.ss_sync_push(
  p_actor uuid, p_table text, p_rows jsonb, p_owner text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SET search_path = public SET lock_timeout = '2s' AS $$
DECLARE
  item jsonb;
  stored jsonb;
  incoming jsonb;
  cols text;
  sets text;
  key uuid;
  state text;
  newer timestamptz;
  older timestamptz;
  results jsonb := '[]';
  applied uuid[] := '{}';
BEGIN
  IF p_table NOT IN ('bus_type', 'route', 'stop', 'route_stop', 'baseline_schedule',
                     'baseline_fare', 'app_setting', 'favorite')
     OR (p_table = 'favorite' AND p_owner IS DISTINCT FROM 'account_uuid') THEN
    PERFORM ss_fail('FORBIDDEN');
  END IF;

  FOR item IN SELECT * FROM jsonb_array_elements(p_rows) LOOP
    key := (item->>'uuid')::uuid;
    stored := NULL;
    BEGIN
      EXECUTE format('SELECT to_jsonb(t) FROM public.%I t WHERE uuid = $1 FOR UPDATE', p_table)
        INTO stored USING key;
      SELECT string_agg(quote_ident(k), ', ') INTO cols FROM jsonb_object_keys(item) AS k;

      IF stored IS NULL THEN
        EXECUTE format('INSERT INTO public.%1$I (%2$s) SELECT %2$s '
                       'FROM jsonb_populate_record(NULL::public.%1$I, $1)', p_table, cols)
          USING item;
        state := 'applied';
      ELSIF p_owner IS NOT NULL AND stored->>p_owner IS DISTINCT FROM p_actor::text THEN
        state := 'forbidden';
        stored := NULL;  -- never reveal another rider's row
      ELSE
        EXECUTE format('SELECT to_jsonb(r) FROM jsonb_populate_record(NULL::public.%I, $1) r',
                       p_table) INTO incoming USING item;
        newer := (incoming->>'updated_at')::timestamptz;
        older := COALESCE((stored->>'updated_at')::timestamptz, '-infinity');
        -- Strictly newer wins; a delete also wins a tie.
        IF newer > older OR (newer = older AND incoming->>'archived_at' IS NOT NULL
                             AND stored->>'archived_at' IS NULL) THEN
          SELECT string_agg(quote_ident(k), ', ') INTO sets FROM jsonb_object_keys(item) AS k
          WHERE k NOT IN ('uuid', 'created_by', 'created_at', 'account_uuid');
          EXECUTE format('UPDATE public.%1$I SET (%2$s) = (SELECT %2$s '
                         'FROM jsonb_populate_record(NULL::public.%1$I, $1)) WHERE uuid = $2',
                         p_table, sets) USING item, key;
          state := 'applied';
        ELSIF NOT EXISTS (
            SELECT 1 FROM jsonb_object_keys(item) AS k
            WHERE k NOT IN ('created_by', 'created_at', 'account_uuid')
              AND incoming->k IS DISTINCT FROM stored->k) THEN
          state := 'unchanged';  -- a repeat of what is already stored
        ELSE
          state := 'stale';
        END IF;
      END IF;
    EXCEPTION
      WHEN unique_violation THEN state := 'conflict'; stored := NULL;
      WHEN check_violation OR not_null_violation OR data_exception THEN
        state := 'invalid'; stored := NULL;
    END;

    IF state = 'applied' THEN applied := applied || key; END IF;
    results := results || jsonb_build_object('uuid', key, 'status', state,
      'row', CASE WHEN state = 'stale' THEN stored - 'id' END);
  END LOOP;

  IF p_owner IS NULL AND cardinality(applied) > 0 THEN
    PERFORM ss_audit(p_actor, p_table || '.sync', p_table, NULL,
                     jsonb_build_object('uuids', applied));
  END IF;
  RETURN results;
END $$;

REVOKE ALL ON FUNCTION public.ss_touch() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ss_sync_push(uuid, text, jsonb, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ss_sync_push(uuid, text, jsonb, text) TO service_role;

INSERT INTO public.schema_version (version, kind) VALUES ('v1.0.2', 'migration')
ON CONFLICT (version) DO NOTHING;

COMMIT;
