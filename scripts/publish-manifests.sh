#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$VERSION}"
IMAGE="${IMAGE_REPOSITORY:-${REGISTRY_URL:-docker.io/futrou}/$NAME}"

if [[ -z "${DOCKERHUB_USERNAME:-}" || -z "${DOCKERHUB_TOKEN:-}" ]]; then
    echo "Set DOCKERHUB_USERNAME and DOCKERHUB_TOKEN to publish image manifests." >&2
    exit 1
fi
echo "$DOCKERHUB_TOKEN" | docker login --username "$DOCKERHUB_USERNAME" --password-stdin docker.io

publish_variant() {
    local suffix="$1"
    local amd64="${IMAGE}:${VERSION}${suffix}-amd64"
    local arm64="${IMAGE}:${VERSION}${suffix}-arm64"
    local latest_amd64="${IMAGE}:latest${suffix}-amd64"
    local latest_arm64="${IMAGE}:latest${suffix}-arm64"

    docker buildx imagetools create -t "$latest_amd64" "$amd64"
    docker buildx imagetools create -t "$latest_arm64" "$arm64"
    docker buildx imagetools create -t "${IMAGE}:${VERSION}${suffix}" "$amd64" "$arm64"
    docker buildx imagetools create -t "${IMAGE}:latest${suffix}" "$latest_amd64" "$latest_arm64"
}

publish_variant ""
publish_variant "-min"
