/*
  Currently, keeping a record's 'last updated' timestamp correct relies on every bit of code (and every data fix) that
  updates it remembering to also set `date_updated`, `updated_at` or `modified`. When this is missed the timestamp
  becomes inaccurate.

  To resolve this, we are moving the responsibility to the database. This migration

  - creates a trigger function for each of the 'last updated' column names we use
  - adds a `BEFORE UPDATE` trigger to every table in the `idm` schema (except those we have chosen to exclude) that
    sets the relevant column to the current timestamp whenever a record is updated

  If an update explicitly sets the 'last updated' column, for example, a data fix that needs it to be a specific value,
  the trigger will leave that value as is.
*/

BEGIN;

-- 1. Create a trigger function for each of the 'last updated' column names we use. If the column is unchanged we assume
-- the update didn't set it, so we set it to now. Otherwise, we keep the value the update explicitly set.
CREATE OR REPLACE FUNCTION idm.set_date_updated()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.date_updated IS NOT DISTINCT FROM OLD.date_updated THEN
    NEW.date_updated := NOW();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 2. Add a trigger to each table in the `idm` schema that has a 'last updated' column, excluding those we don't want
-- one on.
DO $$
DECLARE
  target RECORD;
BEGIN
  FOR target IN
    SELECT
      c.table_name
    FROM
      information_schema.columns c
    INNER JOIN
      information_schema.tables t
      ON t.table_schema = c.table_schema
      AND t.table_name = c.table_name
    WHERE
      c.table_schema = 'idm'
      AND t.table_type = 'BASE TABLE'
      AND c.column_name = 'date_updated'
      AND c.table_name <> 'migrations'
  LOOP
    EXECUTE format(
      'CREATE TRIGGER set_date_updated BEFORE UPDATE ON idm.%I FOR EACH ROW EXECUTE FUNCTION idm.set_date_updated()',
      target.table_name
    );
  END LOOP;
END
$$;

COMMIT;
