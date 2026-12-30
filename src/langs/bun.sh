#!/usr/bin/env bash
set -euo pipefail

expected="${BUN_VERSION:?BUN_VERSION must be set}"
actual="$(bun --version)"
[[ "$actual" == "$expected" ]] || { echo "Bun: expected $expected, got $actual" >&2; exit 1; }
bun -e 'console.log("Bun runtime works")'
