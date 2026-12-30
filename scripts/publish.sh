#!/bin/bash
# Pushes images made by build.sh for this host's architecture. Needs `docker login` first.
# Usage: publish.sh [version] [server|desktop|all]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$SERVERLET_IMAGE_VERSION}"
VARIANT="${2:-all}"
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
IMAGE="$REGISTRY_URL/$SERVERLET_IMAGE_NAME"

case "$VARIANT" in
    all) docker push "$IMAGE:$VERSION-$ARCH"; docker push "$IMAGE:$VERSION-desktop-$ARCH" ;;
    server) docker push "$IMAGE:$VERSION-$ARCH" ;;
    desktop) docker push "$IMAGE:$VERSION-desktop-$ARCH" ;;
    *) echo "Usage: $0 [version] [server|desktop|all]" >&2; exit 64 ;;
esac
