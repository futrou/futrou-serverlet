#!/bin/bash
# Publishes the images made by build.sh. Needs `docker login` first.
# Usage: publish.sh [version] [server|desktop|all] [push|manifests]
#   push (default)  pushes this host's architecture
#   manifests       once both architectures are pushed, joins them into <version>, its <major.minor> and latest,
#                   on every registry of REGISTRY_URL
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VERSION="${1:-$VERSION}"
VARIANT="${2:-all}"
STEP="${3:-push}"
IFS=, read -ra REGISTRIES <<< "$REGISTRY_URL"
IMAGE="${REGISTRIES[0]}/$NAME"

usage() { echo "Usage: $0 [version] [server|desktop|all] [push|manifests]" >&2; exit 64; }

# A released version is not published over from another commit, as "Re-run failed jobs" of an old release would do.
# Checked in every publishing job, because that does not repeat the earlier ones. An annotated tag lists its commit last.
if [[ -n "${GITHUB_SHA:-}" ]]; then
    refs="$(git ls-remote origin "refs/tags/v$VERSION" "refs/tags/v$VERSION^{}")"
    released="$(tail -1 <<< "$refs" | cut -f1)"
    [[ -z "$released" || "$released" == "$GITHUB_SHA" ]] \
        || { echo "v$VERSION is released from another commit, not publishing $GITHUB_SHA" >&2; exit 1; }
fi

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

# tag <tag> <tag>...: the first tag, on every registry, gets the images that the others have on the first one
tag() {
    local name="$1" registry source targets=() sources=()
    shift
    for registry in "${REGISTRIES[@]}"; do targets+=(-t "$registry/$NAME:$name"); done
    for source in "$@"; do sources+=("$IMAGE:$source"); done
    docker buildx imagetools create "${targets[@]}" "${sources[@]}"
}

# <alias> and its per-architecture tags point to the images of this version
join() {
    local alias="$1" suffix="$2" arch
    for arch in amd64 arm64; do
        tag "$alias${suffix}-$arch" "$VERSION${suffix}-$arch"
    done
    tag "$alias${suffix}" "$VERSION${suffix}-amd64" "$VERSION${suffix}-arm64"
}

# newest <pattern>: whether no released version that matches it is higher than this one
newest() {
    local tags
    tags="$(git ls-remote --tags --refs origin 'v*')"
    tags="$(sed -n 's#.*refs/tags/v\([0-9]*\.[0-9]*\.[0-9]*\)$#\1#p' <<< "$tags" | grep "$1" || true)"
    [[ "$(printf '%s\n' "$VERSION" $tags | sort -V | tail -1)" == "$VERSION" ]]
}

manifests() {
    local suffix="$1" series
    join "$VERSION" "$suffix"
    # Publishing an older version does not move latest or its major.minor back
    if newest .; then join latest "$suffix"; fi
    # 26.04.3 also moves 26.04, so that a user can stay on it and still get its patch releases
    if [[ "$VERSION" =~ ^([0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
        series="${BASH_REMATCH[1]}"
        if newest "^${series//./\\.}\\."; then join "$series" "$suffix"; fi
    fi
}

case "$STEP" in
    push|manifests) for suffix in "${suffixes[@]}"; do "$STEP" "$suffix"; done ;;
    *) usage ;;
esac
