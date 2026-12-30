#!/usr/bin/env bash
set -euo pipefail

expected="${RUBY_VERSION:?RUBY_VERSION must be set}"
actual="$(ruby -e 'print RUBY_VERSION')"
[[ "$actual" == "$expected" ]] || { echo "Ruby: expected $expected, got $actual" >&2; exit 1; }
ruby -e 'abort "Ruby runtime failed" unless RUBY_PLATFORM.include?("linux"); puts "Ruby runtime works"'
