#!/bin/bash
# Publishes the images made by build.sh. Needs `docker login` first.
# Usage: publish.sh [version] [server|desktop|all] [push|manifests]
#   push (default)  pushes this host's architecture
#   manifests       once both architectures are pushed, joins them into <version>, its <major.minor> and latest
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$VERSION}"
VARIANT="${2:-all}"
STEP="${3:-push}"
IMAGE="$REGISTRY_URL/$NAME"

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

# <alias> and its per-architecture tags point to the images of this version
join() {
    local alias="$1" suffix="$2" arch
    for arch in amd64 arm64; do
        docker buildx imagetools create -t "$IMAGE:$alias${suffix}-$arch" "$IMAGE:$VERSION${suffix}-$arch"
    done
    docker buildx imagetools create -t "$IMAGE:$alias${suffix}" \
        "$IMAGE:$VERSION${suffix}-amd64" "$IMAGE:$VERSION${suffix}-arm64"
}

manifests() {
    local suffix="$1"
    docker buildx imagetools create -t "$IMAGE:$VERSION${suffix}" \
        "$IMAGE:$VERSION${suffix}-amd64" "$IMAGE:$VERSION${suffix}-arm64"
    join latest "$suffix"
    # 26.04.3 also moves 26.04, so that a user can stay on it and still get its patch releases
    if [[ "$VERSION" =~ ^([0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
        join "${BASH_REMATCH[1]}" "$suffix"
    fi
}

case "$STEP" in
    push|manifests) for suffix in "${suffixes[@]}"; do "$STEP" "$suffix"; done ;;
    *) usage ;;
esac
