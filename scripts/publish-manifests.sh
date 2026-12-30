#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$VERSION}"
# Needs `docker login` first
IMAGE="$REGISTRY_URL/$NAME"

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
