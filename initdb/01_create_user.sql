
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

ALTER DATABASE qk3data SET timescaledb.telemetry_level = 'off';

CREATE EXTENSION IF NOT EXISTS timescaledb;
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

GRANT ALL ON SCHEMA public TO qk3data;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO qk3data;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO qk3data;
-- Script tạm thời để tạo user qk3data trong database đã tồn tại
-- Chạy: docker exec -i <container_id> psql -U postgres -d qk3data < fix_user.sql

-- Tạo user qk3data nếu chưa tồn tại
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_user WHERE usename = 'qk3data') THEN
    CREATE USER qk3data WITH PASSWORD 'qk3data';
    RAISE NOTICE 'User qk3data đã được tạo';
  ELSE
    ALTER USER qk3data WITH PASSWORD 'qk3data';
    RAISE NOTICE 'User qk3data đã tồn tại, đã cập nhật password';
  END IF;
END
$$;

-- Grant quyền
GRANT ALL PRIVILEGES ON DATABASE qk3data TO qk3data;

\c qk3data

GRANT ALL ON SCHEMA public TO qk3data;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO qk3data;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO qk3data;

