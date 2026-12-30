#!/bin/bash
# Packages of the normal image, kept minimal: no recommended packages, no compilers
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends \
    bash bsdextrautils ca-certificates curl dbus dnsutils docker.io docker-buildx docker-compose-v2 git iproute2 iputils-ping jq libatomic1 libdb5.3t64 \
    libffi8 libgdbm-compat4t64 libgdbm6t64 libgmp10 libncurses6 libreadline8t64 libssl3t64 libstdc++6 libyaml-0-2 \
    libbz2-1.0 liblzma5 libsqlite3-0 libuuid1 libzstd1 \
    locales netcat-openbsd procps sudo systemd systemd-sysv tzdata unzip wget xz-utils zip zlib1g
locale-gen en_US.UTF-8
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/* /tmp/* /var/tmp/* /root/.bash_history
