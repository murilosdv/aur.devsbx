#!/usr/bin/env bash
# Stops and removes the containers whose name starts with a prefix. Volumes, images and networks are kept.
#   scripts/docker-down.sh                sbx- and aur-
#   scripts/docker-down.sh aur,another    sbx-, aur- and another-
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
    containers=$(docker_cmd ps -aq --filter "name=^${prefix}-")
    if [ -z "$containers" ]; then
        echo "${prefix}-*: nothing to take down"
        continue
    fi
    echo "${prefix}-*: taking down"
    docker_cmd stop $containers
    docker_cmd rm $containers
done
