#!/usr/bin/env bash
set -euo pipefail

expected="${NODE_VERSION:?NODE_VERSION must be set}"
actual="$(node --version)"
[[ "$actual" == "v$expected" ]] || { echo "Node.js: expected v$expected, got $actual" >&2; exit 1; }
node -e 'if (process.platform !== "linux") process.exit(1); console.log("Node.js runtime works")'
