/* Revert the changes made in the up migration */

BEGIN;

-- 1. Drop the `set_date_updated` triggers from every table in the `idm` schema they were added to
DO $$
DECLARE
  target RECORD;
BEGIN
  FOR target IN
    SELECT
      c.relname AS table_name,
      t.tgname AS trigger_name
    FROM
      pg_trigger t
    INNER JOIN
      pg_class c
      ON c.oid = t.tgrelid
    INNER JOIN
      pg_namespace n
      ON n.oid = c.relnamespace
    WHERE
      n.nspname = 'idm'
      AND NOT t.tgisinternal
      AND t.tgname = 'set_date_updated'
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I ON idm.%I', target.trigger_name, target.table_name);
  END LOOP;
END
$$;

-- 2. Drop the trigger functions
DROP FUNCTION IF EXISTS idm.set_date_updated();

COMMIT;
