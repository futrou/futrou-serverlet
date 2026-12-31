#!/bin/bash
# Compilers, headers and cosign to build Ruby and Python. The image ships without them; the version
# managers run this when they need to build.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
    autoconf bison build-essential cosign libbz2-dev libffi-dev \
    liblzma-dev libreadline-dev libssl-dev libyaml-dev libzstd-dev pkg-config \
    zlib1g-dev
rm -rf /var/lib/apt/lists/* /var/cache/apt/*
touch /var/lib/futrou-build-deps
