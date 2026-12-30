#!/usr/bin/env bash
# Pushes images made by build.sh for this host's architecture. Needs `docker login` first.
# Usage: publish.sh [version] [full|min|all]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$VERSION}"
VARIANT="${2:-all}"
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
IMAGE="$REGISTRY_URL/$NAME"

case "$VARIANT" in
    all) docker push "$IMAGE:$VERSION-$ARCH"; docker push "$IMAGE:$VERSION-min-$ARCH" ;;
    full) docker push "$IMAGE:$VERSION-$ARCH" ;;
    min) docker push "$IMAGE:$VERSION-min-$ARCH" ;;
    *) echo "Usage: $0 [version] [full|min|all]" >&2; exit 64 ;;
esac
