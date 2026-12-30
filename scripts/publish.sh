#!/bin/bash
# Publishes the images made by build.sh. Needs `docker login` first.
# Usage: publish.sh [version] [server|desktop|all] [push|manifests]
#   push (default)  pushes this host's architecture
#   manifests       once both architectures are pushed, joins them into <version>, its <major.minor> and latest
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$SERVERLET_IMAGE_VERSION}"
VARIANT="${2:-all}"
STEP="${3:-push}"
IMAGE="$REGISTRY_URL/$SERVERLET_IMAGE_NAME"

usage() { echo "Usage: $0 [version] [server|desktop|all] [push|manifests]" >&2; exit 64; }

case "$VARIANT" in
    all) suffixes=("" "-desktop") ;;
    server) suffixes=("") ;;
    desktop) suffixes=("-desktop") ;;
    *) usage ;;
esac

push() {
    local suffix="$1" arch
    arch="$(uname -m)"
    case "$arch" in
        x86_64) arch=amd64 ;;
        aarch64|arm64) arch=arm64 ;;
        *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
    esac
    docker push "$IMAGE:$VERSION${suffix}-$arch"
}

manifests() {
    local suffix="$1"
    local amd64="${IMAGE}:${VERSION}${suffix}-amd64"
    local arm64="${IMAGE}:${VERSION}${suffix}-arm64"
    local latest_amd64="${IMAGE}:latest${suffix}-amd64"
    local latest_arm64="${IMAGE}:latest${suffix}-arm64"

    docker buildx imagetools create -t "$latest_amd64" "$amd64"
    docker buildx imagetools create -t "$latest_arm64" "$arm64"
    docker buildx imagetools create -t "${IMAGE}:${VERSION}${suffix}" "$amd64" "$arm64"
    docker buildx imagetools create -t "${IMAGE}:latest${suffix}" "$latest_amd64" "$latest_arm64"
    # 26.04.3 also moves 26.04
    if [[ "$VERSION" =~ ^([0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
        docker buildx imagetools create -t "${IMAGE}:${BASH_REMATCH[1]}${suffix}" "$amd64" "$arm64"
    fi
}

case "$STEP" in
    push|manifests) for suffix in "${suffixes[@]}"; do "$STEP" "$suffix"; done ;;
    *) usage ;;
esac
