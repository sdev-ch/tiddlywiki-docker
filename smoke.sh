#!/bin/sh
# Run against a disposable volume, independently of the user's Compose project.
set -eu
image=${1:-tiddlywiki:latest}
name="wiki-test-$$"
volume=$(docker volume create)
cleanup() {
  docker rm -f "$name" >/dev/null 2>&1 || :
  docker volume rm "$volume" >/dev/null
}
trap cleanup EXIT
export PASSWORD=$(openssl rand -hex 24)
start() {
  docker run -d --name "$name" -v "$volume:/wiki" -p 127.0.0.1::8080 \
    -e USERNAME=test -e PASSWORD "$image" >/dev/null
  url="http://$(docker port "$name" 8080/tcp)"
  curl -fsS --retry 15 --retry-delay 1 --retry-all-errors --max-time 5 -u "test:$PASSWORD" "$url/status" >/dev/null 2>&1 || {
    docker logs "$name" >&2
    exit 1
  }
  echo "Checking anonymous request on $url"
  test "$(curl -s -o /dev/null -w '%{http_code}' "$url/status")" = 401
}
start
path=/recipes/default/tiddlers/Persistence
curl -fsS -u "test:$PASSWORD" -X PUT -H 'X-Requested-With: TiddlyWiki' \
  -H 'Content-Type: application/json' -d '{"text":"saved-on-disk"}' "$url$path"
sleep 2
echo "Checking saved data"
docker stop "$name" >/dev/null
docker rm "$name" >/dev/null
start
echo "Reading saved note"
curl -fsS -u "test:$PASSWORD" "$url$path" | grep -q saved-on-disk
echo 'Authentication and persistence passed.'
