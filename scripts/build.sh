#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env

CURRENT_OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
CURRENT_ARCH="$(uname -m)"
case "$CURRENT_ARCH" in
    x86_64) CURRENT_ARCH=amd64 ;;
    aarch64|arm64) CURRENT_ARCH=arm64 ;;
    *) echo "Unsupported architecture: $CURRENT_ARCH" >&2; exit 1 ;;
esac
PLATFORM="$CURRENT_OS/$CURRENT_ARCH"
TAG="${1:-$VERSION}"
REGISTRY_URL="${REGISTRY_URL:-docker.io/futrou}"
IMAGE="$REGISTRY_URL/$NAME"

docker build --platform "$PLATFORM" \
    --build-arg IMAGE_VERSION="$TAG" \
    --build-arg NODE_VERSION="$NODE_VERSION" \
    --build-arg NVM_VERSION="$NVM_VERSION" \
    --build-arg BUN_VERSION="$BUN_VERSION" \
    --build-arg RUBY_VERSION="$RUBY_VERSION" \
    --build-arg GO_VERSION="$GO_VERSION" \
    -t "$IMAGE:$TAG-$CURRENT_ARCH" --progress=plain -f Dockerfile .
docker build --platform "$PLATFORM" \
    --build-arg IMAGE_VERSION="$TAG" \
    -t "$IMAGE:$TAG-min-$CURRENT_ARCH" --progress=plain -f Dockerfile.min .

echo "Built $IMAGE:$TAG-$CURRENT_ARCH and $IMAGE:$TAG-min-$CURRENT_ARCH for $PLATFORM"
