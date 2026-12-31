#!/bin/bash
# Prints the changelog of a release: the commits since the release before it, grouped by the type that each
# subject starts with (AGENTS.md). Needs the whole history and the tags, the tag v<version> included.
# Usage: changelog.sh <version>
set -euo pipefail

version="${1:?Usage: $0 <version>}"
repository="https://github.com/${GITHUB_REPOSITORY:-futrou/futrou-serverlet}"
previous="$({ git tag --list 'v*'; echo "v$version"; } | sort -uV | grep -Fx -B1 "v$version" | head -n -1)"
subjects="$(git log --no-merges --format=%s "${previous:+$previous..}v$version" | grep -vx 'Build - bump the version' || true)"

# section <title> <types>
section() {
    local lines
    lines="$(sed -nE "s/^($2) - (.)/- \u\2/p" <<< "$subjects")"
    [[ -z "$lines" ]] || printf '## %s\n\n%s\n\n' "$1" "$lines"
}

section "New" "Feat"
section "Fixes" "Fix"
section "Performance" "Perf"
section "Other changes" "Refactor|Docs|Test|Build|Chore"

if [[ -n "$previous" ]]; then
    echo "**Full changelog**: $repository/compare/$previous...v$version"
else
    echo "**Full changelog**: $repository/commits/v$version"
fi
