-- Databases the devsbx services keep on the shared Postgres. make postgres-init runs every script here; each must be safe to run again.
SELECT 'CREATE DATABASE sonar' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'sonar')\gexec
