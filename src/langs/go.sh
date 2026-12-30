#!/usr/bin/env bash
set -euo pipefail

expected="go${GO_VERSION:?GO_VERSION must be set}"
actual="$(go version | awk '{print $3}')"
[[ "$actual" == "$expected" ]] || { echo "Go: expected $expected, got $actual" >&2; exit 1; }
go env GOOS >/dev/null
echo "Go runtime works"
