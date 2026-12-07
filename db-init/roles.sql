-- PoC: database roles used by the pgAdmin server entries (passwords hardcoded)
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'db_readonly') THEN
    CREATE ROLE db_readonly LOGIN;
  END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'db_write') THEN
    CREATE ROLE db_write LOGIN;
  END IF;
END
$$;

ALTER ROLE db_readonly WITH LOGIN PASSWORD 'readonly123';
ALTER ROLE db_write WITH LOGIN PASSWORD 'write123';

GRANT pg_read_all_data TO db_readonly;
GRANT pg_read_all_data, pg_write_all_data TO db_write;
