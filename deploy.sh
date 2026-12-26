#!/bin/sh
set -eu
cd "$(dirname "$0")"
case "${1:-hub}" in
  local)
    export IMAGE_NAME=tiddlywiki:latest
    docker compose config -q
    if [ -n "${NPM_CA_FILE:-}" ]; then
      docker build --secret "id=npm_ca,src=$NPM_CA_FILE" -t "$IMAGE_NAME" .
    else
      docker build -t "$IMAGE_NAME" .
    fi
    ;;
  hub)
    export IMAGE_NAME="${HUB_IMAGE:-sdevch/tiddlywiki:latest}"
    docker compose config -q
    current=$(docker compose ps -aq tiddlywiki)
    if [ -n "$current" ] && [ "$(docker inspect -f '{{.Config.Image}}' "$current")" = "tiddlywiki:latest" ]; then
      echo "Local build detected. Back up and stop this project with docker compose down before switching to Hub." >&2
      exit 1
    fi
    docker compose pull
    ;;
  *) echo 'Usage: ./deploy.sh [local|hub]' >&2; exit 2 ;;
esac
docker compose up -d --wait --wait-timeout 90
docker compose ps
