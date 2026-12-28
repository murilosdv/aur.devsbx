-- Databases the devsbx services keep on the shared Postgres. sbx-prepare runs every script here each time a service that needs it starts; each must be safe to run again.
SELECT 'CREATE DATABASE sonar' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'sonar')\gexec
