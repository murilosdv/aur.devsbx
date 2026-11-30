#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

docker_cmd() { if command -v docker > /dev/null; then docker "$@"; else wsl -e docker "$@"; fi; }

for script in config/postgres/init/*.sql; do
    echo "$script"
    docker_cmd exec -i sbx-postgres psql -U postgres -v ON_ERROR_STOP=1 < "$script"
done
