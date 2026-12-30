#!/usr/bin/env bash
# Usage: build.sh [version] [full|min|all]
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
IMAGE="$REGISTRY_URL/$NAME"
# Links the published package to the repository
SOURCE_LABEL="org.opencontainers.image.source=https://github.com/futrou/futrou-serverlet"

build_full() {
    docker build --platform "$PLATFORM" \
        --build-arg IMAGE_VERSION="$TAG" \
        --build-arg NODE_VERSION="$NODE_VERSION" \
        --build-arg NVM_VERSION="$NVM_VERSION" \
        --build-arg BUN_VERSION="$BUN_VERSION" \
        --build-arg RUBY_VERSION="$RUBY_VERSION" \
        --build-arg GO_VERSION="$GO_VERSION" \
        --label "$SOURCE_LABEL" \
        -t "$IMAGE:$TAG-$CURRENT_ARCH" --progress=plain -f Dockerfile .
    echo "Built $IMAGE:$TAG-$CURRENT_ARCH"
}

build_min() {
    docker build --platform "$PLATFORM" \
        --build-arg IMAGE_VERSION="$TAG" \
        --label "$SOURCE_LABEL" \
        -t "$IMAGE:$TAG-min-$CURRENT_ARCH" --progress=plain -f Dockerfile.min .
    echo "Built $IMAGE:$TAG-min-$CURRENT_ARCH"
}

case "$VARIANT" in
    all) build_full; build_min ;;
    full) build_full ;;
    min) build_min ;;
    *) echo "Usage: $0 [version] [full|min|all]" >&2; exit 64 ;;
esac
