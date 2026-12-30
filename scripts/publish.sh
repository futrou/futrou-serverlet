#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$VERSION}"
ARCH="${2:-$(uname -m)}"
case "$ARCH" in
    x86_64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    amd64) ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
IMAGE="${IMAGE_REPOSITORY:-${REGISTRY_URL:-docker.io/futrou}/$NAME}"

if [[ -z "${DOCKERHUB_USERNAME:-}" || -z "${DOCKERHUB_TOKEN:-}" ]]; then
    echo "Set DOCKERHUB_USERNAME and DOCKERHUB_TOKEN to publish images." >&2
    exit 1
fi

echo "$DOCKERHUB_TOKEN" | docker login --username "$DOCKERHUB_USERNAME" --password-stdin docker.io

publish_variant() {
    local dockerfile="$1" suffix="$2" tag="${IMAGE}:${VERSION}${suffix}-${ARCH}"
    local -a build_args=(--build-arg "IMAGE_VERSION=$VERSION")
    if [[ "$dockerfile" == Dockerfile ]]; then
        build_args+=(
            --build-arg "NODE_VERSION=$NODE_VERSION"
            --build-arg "NVM_VERSION=$NVM_VERSION"
            --build-arg "BUN_VERSION=$BUN_VERSION"
            --build-arg "RUBY_VERSION=$RUBY_VERSION"
            --build-arg "GO_VERSION=$GO_VERSION"
        )
    fi
    docker buildx build --platform "linux/$ARCH" "${build_args[@]}" \
        -f "$dockerfile" --push -t "$tag" "$ROOT_DIR"
}

publish_variant Dockerfile ""
publish_variant Dockerfile.min "-min"
echo "Published architecture-specific images for linux/$ARCH at version $VERSION"
