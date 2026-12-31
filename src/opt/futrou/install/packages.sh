#!/bin/bash
# Packages of the normal image, kept minimal: no recommended packages, no compilers
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
    bash bind9-host ca-certificates curl dbus git git-lfs iproute2 iputils-ping jq libatomic1 \
    libffi8 libreadline8t64 libssl3t64 libstdc++6 libyaml-0-2 \
    libbz2-1.0 liblzma5 libzstd1 \
    procps sudo systemd systemd-sysv traceroute tzdata unzip wget xz-utils zip zlib1g
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/* /tmp/* /var/tmp/* /root/.bash_history
