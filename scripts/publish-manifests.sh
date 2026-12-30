#!/bin/bash
# Joins the images of both architectures into <version> and latest. Needs `docker login` first.
# Usage: publish-manifests.sh [version] [server|desktop|all]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$SERVERLET_IMAGE_VERSION}"
VARIANT="${2:-all}"
IMAGE="$REGISTRY_URL/$SERVERLET_IMAGE_NAME"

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

case "$VARIANT" in
    all) publish_variant ""; publish_variant "-desktop" ;;
    server) publish_variant "" ;;
    desktop) publish_variant "-desktop" ;;
    *) echo "Usage: $0 [version] [server|desktop|all]" >&2; exit 64 ;;
esac
