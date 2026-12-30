#!/bin/bash
# Removes what the built and downloaded runtimes do not need to run, before they are copied into the image.
set -euo pipefail

# Static libraries
find /opt -type f -name '*.a' -delete
# Debug symbols of what was compiled here. Downloaded programs stay as their projects signed them.
find /opt/rbenv /opt/pvm -type f \( -name '*.so' -o -name '*.so.*' -o -perm -u+x \) -print0 |
    while IFS= read -r -d '' file; do
        [[ "$(head -c4 "$file" | tr -d '\0')" != $'\x7fELF' ]] || strip --strip-unneeded "$file"
    done
# Headers of Node.js (node-gyp downloads them when it needs them) and manuals
rm -rf /opt/nvm/versions/*/include /opt/nvm/versions/*/share/{doc,man}
# Go's tests of itself and its documentation
rm -rf /opt/gvm/versions/*/{api,doc,misc,test}
find /opt/gvm/versions/*/src \( -name '*_test.go' -o -name testdata \) -prune -exec rm -rf {} +
# Python's editor, Tk interface (there is no Tk) and byte code, which it writes again
rm -rf /opt/pvm/versions/*/lib/python*/{idlelib,tkinter,turtledemo}
find /opt/pvm -type d -name __pycache__ -prune -exec rm -rf {} +
# Downloaded gem archives
rm -rf /opt/rbenv/versions/*/lib/ruby/gems/*/cache/*
