#!/bin/bash
# Usage: build.sh [version] [server|desktop|all]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env

CURRENT_ARCH="$(uname -m)"
case "$CURRENT_ARCH" in
    x86_64) CURRENT_ARCH=amd64 ;;
    aarch64|arm64) CURRENT_ARCH=arm64 ;;
    *) echo "Unsupported architecture: $CURRENT_ARCH" >&2; exit 1 ;;
esac
PLATFORM="linux/$CURRENT_ARCH"
TAG="${1:-$VERSION}"
VARIANT="${2:-all}"
IMAGE="${REGISTRY_URL%%,*}/$NAME"
# Links the published package to the repository
SOURCE_LABEL="org.opencontainers.image.source=https://github.com/futrou/futrou-serverlet"

# With CACHE_REPOSITORY set (CI), layers are read from that registry unless CACHE_READ is false, and written back
# when CACHE_WRITE is true. CACHE_SCOPE keeps one kind of run's cache apart from another's.
cache_args() {
    local target="$1" write="$2" ref
    CACHE=()
    [[ -n "${CACHE_REPOSITORY:-}" ]] || return 0
    ref="$CACHE_REPOSITORY:$target-$CURRENT_ARCH${CACHE_SCOPE:-}"
    [[ "${CACHE_READ:-true}" != true ]] || CACHE=(--cache-from "type=registry,ref=$ref")
    if [[ "${CACHE_WRITE:-false}" == true && "$write" == true ]]; then
        CACHE+=(--cache-to "type=registry,ref=$ref,mode=max,image-manifest=true,oci-mediatypes=true")
    fi
}

build_server() {
    # A desktop build only reads this cache: the server build has already written it
    cache_args server "$([[ "$VARIANT" == desktop ]] && echo false || echo true)"
    docker build --platform "$PLATFORM" --provenance=false --pull "${CACHE[@]}" \
        --build-arg BUILD_DATE="$(date -u +%F)" \
        --build-arg BASE_IMAGE="$BASE_IMAGE" \
        --build-arg SERVERLET_IMAGE_NAME="$NAME" \
        --build-arg SERVERLET_IMAGE_VERSION="$TAG" \
        --build-arg NODE_VERSION="$NODE_VERSION" \
        --build-arg BUN_VERSION="$BUN_VERSION" \
        --build-arg RUBY_VERSION="$RUBY_VERSION" \
        --build-arg GO_VERSION="$GO_VERSION" \
        --build-arg PYTHON_VERSION="$PYTHON_VERSION" \
        --label "$SOURCE_LABEL" \
        -t "$IMAGE:$TAG-$CURRENT_ARCH" --progress=plain -f Dockerfile .
    echo "Built $IMAGE:$TAG-$CURRENT_ARCH"
}

# Needs the normal image, which it builds on
build_desktop() {
    cache_args desktop true
    docker build --platform "$PLATFORM" --provenance=false "${CACHE[@]}" \
        --build-arg BUILD_DATE="$(date -u +%F)" \
        --build-arg SERVER_IMAGE="$IMAGE:$TAG-$CURRENT_ARCH" \
        --label "$SOURCE_LABEL" \
        -t "$IMAGE:$TAG-desktop-$CURRENT_ARCH" --progress=plain -f Dockerfile.desktop .
    echo "Built $IMAGE:$TAG-desktop-$CURRENT_ARCH"
}

case "$VARIANT" in
    all) build_server; build_desktop ;;
    server) build_server ;;
    desktop) build_server; build_desktop ;;
    *) echo "Usage: $0 [version] [server|desktop|all]" >&2; exit 64 ;;
esac
