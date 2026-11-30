#!/usr/bin/env bash
# Stops the running containers whose name starts with a prefix. Nothing is removed.
#   scripts/docker-stop-containers.sh                sbx- and aur-
#   scripts/docker-stop-containers.sh aur,another    sbx-, aur- and another-
# sbx- and aur- are always included; a prefix is given without the trailing dash.
set -euo pipefail

docker_cmd() { if command -v docker > /dev/null; then docker "$@"; else wsl -e docker "$@"; fi; }

prefixes=("sbx" "aur")

IFS=',' read -r -a extra <<< "${1:-}"
for prefix in ${extra[@]+"${extra[@]}"}; do
    prefix="${prefix//[[:space:]]/}"
    prefix="${prefix%-}"
    [ -z "$prefix" ] && continue
    prefixes+=("$prefix")
done

for prefix in $(printf '%s\n' "${prefixes[@]}" | sort -u); do
    containers=$(docker_cmd ps -q --filter "name=^${prefix}-")
    if [ -z "$containers" ]; then
        echo "${prefix}-*: nothing running"
        continue
    fi
    echo "${prefix}-*: stopping"
    docker_cmd stop $containers
done
