#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env

VARIANT="${1:-all}"
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
IMAGE="${REGISTRY_URL:-docker.io/futrou}/${NAME}:${VERSION}-${ARCH}"
MIN_IMAGE="${REGISTRY_URL:-docker.io/futrou}/${NAME}:${VERSION}-min-${ARCH}"
export OS_NAME="Futrou Serverlet/Ubuntu ${VERSION}"

test_full() {
    echo "Testing $IMAGE"
    docker run --rm --entrypoint /bin/bash \
        -e NODE_VERSION="$NODE_VERSION" -e BUN_VERSION="$BUN_VERSION" \
        -e RUBY_VERSION="$RUBY_VERSION" -e GO_VERSION="$GO_VERSION" -e OS_NAME \
        -v "$ROOT_DIR/src/langs:/tests/langs:ro" \
        "$IMAGE" -lc '
            set -euo pipefail
            [[ "$PWD" == /srv ]]
            . /etc/os-release
            [[ "$PRETTY_NAME" == "$OS_NAME" ]]
            [[ "$LANG" == en_US.UTF-8 ]]
            [[ -z "$(ls -A /var/lib/apt/lists)" ]]
            [[ -z "$(ls -A /var/cache/apt)" ]]
            [[ -x /bin/futrou ]]
            futrou version
            for language in node bun ruby go; do bash "/tests/langs/${language}.sh"; done
        '
}

test_min() {
    echo "Testing $MIN_IMAGE"
    docker run --rm --entrypoint /bin/bash -e OS_NAME "$MIN_IMAGE" -lc '
        set -euo pipefail
        [[ "$PWD" == /srv ]]
        . /etc/os-release
        [[ "$PRETTY_NAME" == "$OS_NAME" ]]
        [[ "$LANG" == en_US.UTF-8 ]]
        [[ -x /bin/futrou ]]
        futrou version
        for language in node bun ruby go; do
            if command -v "$language" >/dev/null 2>&1; then
                echo "Unexpected runtime in minimal image: $language" >&2
                exit 1
            fi
        done
    '
}

case "$VARIANT" in
    all) test_full; test_min ;;
    full) test_full ;;
    min) test_min ;;
    *) echo "Usage: $0 [all|full|min]" >&2; exit 64 ;;
esac
