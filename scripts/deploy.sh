#!/usr/bin/env bash
# Build a versioned image, replace the portfolio container and check its health.
set -u
fail() { echo "Error: $*" >&2; exit 1; }
if (( $# > 1 )); then
    echo "Usage: $0 [version-tag]" >&2
    exit 2
fi
version="${1:-1.0}"
if [[ ! "$version" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]; then
    echo "Error: invalid Docker image tag." >&2
    exit 2
fi
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)" || fail "Cannot locate project."
[[ -f "$root/Dockerfile" && -f "$root/site/index.html" && -f "$root/site/health.txt" ]] || fail "Required project files are missing."
command -v docker >/dev/null || fail "Docker is not installed."
docker info >/dev/null || fail "Docker service or permissions unavailable."
image="mysite:$version"
container="portfolio"
docker build -t "$image" "$root" || fail "Image build failed."
old_names=$(docker ps -a --format '{{.Names}}') || fail "Could not inspect containers."
if grep -qxF "$container" <<< "$old_names"; then
    docker stop "$container" || fail "Could not stop old container."
    docker rm "$container" || fail "Could not remove old container."
fi
docker run -d --name "$container" --restart unless-stopped -p 80:80 "$image" || fail "Could not start container."
for attempt in {1..10}; do
    if curl -fsS --max-time 2 http://localhost/health.txt >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
"$root/scripts/healthcheck.sh" || fail "Deployment health check failed."
echo "Deployment successful: $image"
