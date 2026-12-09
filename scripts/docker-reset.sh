#!/usr/bin/env bash
# Resets the devsbx: its containers, images, volumes and network, and everything in data/.
# Anything else in Docker is left alone, unless --prune is given.
#   scripts/docker-reset.sh            only what belongs to devsbx (compose project "devsbx", names "sbx-*")
#   scripts/docker-reset.sh --prune    EVERYTHING in Docker, whatever its prefix or project
# FORCE=1 skips the confirmation.
set -euo pipefail
cd "$(dirname "$0")/.."

docker_cmd() { if command -v docker > /dev/null; then docker "$@"; else wsl -e docker "$@"; fi; }

project="devsbx"
prefix="sbx-"
prune=0

for arg in "$@"; do
    case "$arg" in
        --prune) prune=1 ;;
        *) echo "Unknown option: $arg (only --prune)"; exit 2 ;;
    esac
done

if [ "${FORCE:-}" != "1" ]; then
    if [ "$prune" = "1" ]; then
        echo "This removes EVERY container, image, volume, network and build cache in Docker (not only devsbx),"
        echo "and everything in data/. Configuration under config/ is kept."
    else
        echo "This removes the devsbx containers, images, volumes and network (compose project '$project', names '$prefix*'),"
        echo "and everything in data/. Other Docker resources and config/ are kept."
    fi
    read -r -p "Type 'reset' to continue: " answer
    [ "$answer" = "reset" ] || { echo "Cancelled."; exit 1; }
fi

if [ "$prune" = "1" ]; then
    containers=$(docker_cmd ps -aq)
    [ -z "$containers" ] || docker_cmd rm -f $containers

    images=$(docker_cmd images -aq)
    [ -z "$images" ] || docker_cmd rmi -f $images

    volumes=$(docker_cmd volume ls -q)
    [ -z "$volumes" ] || docker_cmd volume rm -f $volumes

    # Also the networks and the build cache; named volumes are not "unused" to it, so they went above.
    docker_cmd system prune -af --volumes
else
    # Everything compose created for the project: containers (every profile), its volumes, the network and the images of its services.
    docker_cmd compose --profile '*' down --rmi all --volumes --remove-orphans

    # Leftovers that carry the prefix or the project label but are not in the compose file anymore.
    for filter in "name=^${prefix}" "label=com.docker.compose.project=$project"; do
        containers=$(docker_cmd ps -aq --filter "$filter")
        [ -z "$containers" ] || docker_cmd rm -f $containers
    done

    volumes=$(docker_cmd volume ls -q --filter "label=com.docker.compose.project=$project")
    [ -z "$volumes" ] || docker_cmd volume rm -f $volumes

    docker_cmd network rm "$project" 2> /dev/null || true
fi

[ ! -d data ] || find data -mindepth 1 -delete
