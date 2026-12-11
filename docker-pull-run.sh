#!/usr/bin/env bash
# Pull the published image and replace the container using local .env settings.
set -euo pipefail
cd "$(dirname "$0")"

if (( $# > 0 )); then
  echo "Usage: ./docker-pull-run.sh" >&2
  exit 2
fi

if [[ ! -f .env ]]; then
  echo "Missing .env. Create it from .env.example before running this script." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

image=ghcr.io/apilaashy/einserver:latest
FOLDER="${FOLDER:-movies}"
DOWNLOADED_FILE="${DOWNLOADED_FILE:-downloaded}"
URL_DOWNLOADS_FILE="${URL_DOWNLOADS_FILE:-url_downloads}"
CONTAINER_NAME="${CONTAINER_NAME:-ein}"
DOCKER_CPUS="${DOCKER_CPUS:-2}"
DOCKER_CPU_SHARES="${DOCKER_CPU_SHARES:-256}"
DOCKER_MEMORY="${DOCKER_MEMORY:-1280m}"
API_PORT="${API_PORT:-0}"
PORT_ARGS=()
CONTAINER_JELLYFIN_ADDR="${JELLYFINADDR:-}"
case "$CONTAINER_JELLYFIN_ADDR" in
  ""|localhost|127.0.0.1) CONTAINER_JELLYFIN_ADDR="host.docker.internal" ;;
  localhost:*) CONTAINER_JELLYFIN_ADDR="host.docker.internal${CONTAINER_JELLYFIN_ADDR#localhost}" ;;
  127.0.0.1:*) CONTAINER_JELLYFIN_ADDR="host.docker.internal${CONTAINER_JELLYFIN_ADDR#127.0.0.1}" ;;
  http://localhost|http://localhost:*)
    CONTAINER_JELLYFIN_ADDR="http://host.docker.internal${CONTAINER_JELLYFIN_ADDR#http://localhost}" ;;
  https://localhost|https://localhost:*)
    CONTAINER_JELLYFIN_ADDR="https://host.docker.internal${CONTAINER_JELLYFIN_ADDR#https://localhost}" ;;
  http://127.0.0.1|http://127.0.0.1:*)
    CONTAINER_JELLYFIN_ADDR="http://host.docker.internal${CONTAINER_JELLYFIN_ADDR#http://127.0.0.1}" ;;
  https://127.0.0.1|https://127.0.0.1:*)
    CONTAINER_JELLYFIN_ADDR="https://host.docker.internal${CONTAINER_JELLYFIN_ADDR#https://127.0.0.1}" ;;
esac
[[ "$API_PORT" != "0" ]] && PORT_ARGS=(-p "$API_PORT:$API_PORT")

docker pull "$image"

mkdir -p "$FOLDER"
prepare_file() {
  mkdir -p "$(dirname "$1")"
  if [[ -d "$1" ]]; then
    echo "$1 is a directory; choose a file path for the state file." >&2
    exit 1
  fi
  touch "$1"
}
prepare_file "$DOWNLOADED_FILE"
prepare_file "$URL_DOWNLOADS_FILE"

HOST_MOVIES="$(cd "$FOLDER" && pwd)"
HOST_DOWNLOADED="$(cd "$(dirname "$DOWNLOADED_FILE")" && pwd)/$(basename "$DOWNLOADED_FILE")"
HOST_URL_DOWNLOADS="$(cd "$(dirname "$URL_DOWNLOADS_FILE")" && pwd)/$(basename "$URL_DOWNLOADS_FILE")"

if docker container inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
  echo "Replacing container '$CONTAINER_NAME'."
  docker stop "$CONTAINER_NAME"
  docker rm "$CONTAINER_NAME"
fi

docker run -d --name "$CONTAINER_NAME" --restart unless-stopped \
  --cpus "$DOCKER_CPUS" \
  --cpu-shares "$DOCKER_CPU_SHARES" \
  --memory "$DOCKER_MEMORY" --memory-swap "$DOCKER_MEMORY" \
  ${PORT_ARGS[@]+"${PORT_ARGS[@]}"} \
  --env-file .env \
  --add-host host.docker.internal:host-gateway \
  -e JELLYFINADDR="$CONTAINER_JELLYFIN_ADDR" \
  -e FOLDER=/movie \
  -e DOWNLOADED_FILE=/data/downloaded \
  -e URL_DOWNLOADS_FILE=/data/url_downloads \
  -v "$HOST_MOVIES":/movie \
  -v "$HOST_DOWNLOADED":/data/downloaded \
  -v "$HOST_URL_DOWNLOADS":/data/url_downloads \
  "$image"

echo "Container '$CONTAINER_NAME' started. Logs: docker logs -f $CONTAINER_NAME"
