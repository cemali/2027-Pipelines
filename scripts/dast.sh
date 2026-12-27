#!/usr/bin/env bash
# OWASP ZAP attacks a running copy of the image and fails on any alert.
#
#   dast.sh IMAGE
#
# Everything runs in throwaway containers on a private network, so the active attacks
# reach nothing else and need no AWS. The report goes to zap-report/.
set -euo pipefail

image=$1
root=$(cd "$(dirname "$0")/.." && pwd)
name="dast-$$"
report="$root/zap-report"

cleanup() {
  docker rm --force "$name" "$name-zap" >/dev/null 2>&1 || true
  docker network rm "$name" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker build --quiet --tag bluegreen-zap "$root/security/zap" >/dev/null
docker network create --internal "$name" >/dev/null
# Same restrictions as in ECS.
docker run --detach --name "$name" --network "$name" --network-alias app --read-only \
  --env APP_VERSION=dast --env APP_COLOR=blue --env APP_ENVIRONMENT=test "$image" >/dev/null

for _ in {1..30}; do
  status=$(docker inspect --format '{{.State.Health.Status}}' "$name")
  [ "$status" = healthy ] && break
  sleep 1
done
if [ "$status" != healthy ]; then
  echo "The app did not become healthy" >&2
  docker logs "$name" >&2
  exit 1
fi

mkdir -p "$report"
result=0
docker run --name "$name-zap" --network "$name" --volume /zap/wrk bluegreen-zap \
  zap-full-scan.py -t http://app:8080 -c ../rules.tsv -m 1 -T 10 -l WARN -r report.html -J report.json || result=$?
docker cp "$name-zap:/zap/wrk/." "$report" >/dev/null || true
exit "$result"
