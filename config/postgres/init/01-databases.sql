-- Databases the devsbx services keep on the shared Postgres. Safe to run again:
--   make postgres-init
-- Run them all with make postgres-init; each must be safe to run again.
SELECT 'CREATE DATABASE sonar' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'sonar')\gexec
