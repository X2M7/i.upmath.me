#!/bin/bash
# Local-only acceptance gate: no registry push, public ports, or production volumes.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
    amd64) platform=amd64; machine=x86_64 ;;
    arm64) platform=arm64; machine=aarch64 ;;
    *) echo "Usage: $0 amd64|arm64" >&2; exit 2 ;;
esac

command -v docker >/dev/null || { echo 'Docker with Buildx is required.' >&2; exit 2; }
command -v trivy >/dev/null || { echo 'Trivy is required for the image security gate.' >&2; exit 2; }
docker buildx version
docker info --format '{{.OSType}}/{{.Architecture}}'
image="upmath-local-verify:${platform}-$$"
container=
cleanup() {
    result=$?
    if [[ -n "$container" ]]; then
        if [[ "$result" -ne 0 ]]; then docker logs "$container" >&2 || true; fi
        docker rm -f "$container" >/dev/null || true
    fi
    if [[ "$result" -ne 0 ]]; then echo "Verification failed for linux/$platform." >&2; fi
}
trap cleanup EXIT

docker buildx build --platform "linux/$platform" --load --tag "$image" .
[[ "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" == "linux/$platform" ]]
container=$(docker run --detach --network none --platform "linux/$platform" "$image")
ready=false
for ((attempt=0; attempt<90; attempt++)); do
    state=$(docker inspect --format '{{.State.Status}}/{{.State.Health.Status}}' "$container")
    if [[ "$state" == running/healthy ]]; then ready=true; break; fi
    [[ "$state" == running/* ]] || break
    sleep 2
done
[[ "$ready" == true ]] || { echo 'The isolated container did not become healthy.' >&2; exit 1; }
[[ "$(docker exec "$container" uname -m)" == "$machine" ]]
docker exec --user www-data "$container" /opt/texlive/bin/latex --version
docker exec --user www-data "$container" /opt/texlive/bin/dvisvgm --version
docker exec "$container" chown www-data:www-data test/log test/result test/tmp
docker exec --user www-data "$container" php test/autotest.php
docker exec "$container" node --test test/latex-smoke.mjs
docker exec "$container" node test/multiarch-render-smoke.mjs
docker exec --user www-data "$container" php test/cache-fixture.php
docker exec "$container" node test/cache-smoke.mjs http://127.0.0.1

# Use the local engine only, and fail closed on scanner/database errors.
trivy image --image-src docker --scanners vuln --severity HIGH,CRITICAL --exit-code 1 "$image"
echo "Verified linux/$platform: $image"
