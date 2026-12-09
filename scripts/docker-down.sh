#!/usr/bin/env bash
# Stops the containers whose name starts with a prefix; REMOVE=Y also removes them. Volumes, images and networks are kept.
#   scripts/docker-down.sh                sbx- and aur-
#   scripts/docker-down.sh aur,another    sbx-, aur- and another-
# sbx- and aur- are always included; a prefix is given without the trailing dash.
set -euo pipefail

docker_cmd() { if command -v docker > /dev/null; then docker "$@"; else wsl -e docker "$@"; fi; }

remove=0
case "${REMOVE:-}" in [Yy]*|1|true) remove=1 ;; esac

prefixes=("sbx" "aur")

IFS=',' read -r -a extra <<< "${1:-}"
for prefix in ${extra[@]+"${extra[@]}"}; do
    prefix="${prefix//[[:space:]]/}"
    prefix="${prefix%-}"
    [ -z "$prefix" ] && continue
    prefixes+=("$prefix")
done

for prefix in $(printf '%s\n' "${prefixes[@]}" | sort -u); do
    if [ "$remove" = "1" ]; then
        containers=$(docker_cmd ps -aq --filter "name=^${prefix}-")
    else
        containers=$(docker_cmd ps -q --filter "name=^${prefix}-")
    fi

    if [ -z "$containers" ]; then
        echo "${prefix}-*: nothing to do"
        continue
    fi

    echo "${prefix}-*: stopping"
    docker_cmd stop $containers

    if [ "$remove" = "1" ]; then
        echo "${prefix}-*: removing"
        docker_cmd rm $containers
    fi
done
