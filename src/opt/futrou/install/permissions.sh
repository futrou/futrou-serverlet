#!/bin/bash
# Modes of what was copied from src/ (COPY owns it by root, but takes the modes of the checkout)
set -euo pipefail

chmod go-w / /home /opt /usr /usr/bin /usr/share /usr/local /usr/local/bin
# Only what is writable by others, so that Docker's read-only mounts in /etc are left alone
for dir in /etc /opt/futrou /usr/share/futrou /usr/share/backgrounds; do
    [[ ! -d "$dir" ]] || find "$dir" -xdev \( -type f -o -type d \) -perm /022 ! -perm -1000 -exec chmod go-w {} +
done
chmod 755 /usr/bin/{node,bun,go,ruby,python}-vm /opt/futrou/install/*.sh
chmod -R a+rX /usr/share/futrou
chmod 440 /etc/sudoers.d/serverlet
# The home folders are private and their user's own
chmod 700 /root
chown -R serverlet:serverlet /home/serverlet
chmod 750 /home/serverlet
chmod 644 /root/.bashrc /home/serverlet/.bashrc
