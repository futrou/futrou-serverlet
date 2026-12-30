#!/bin/bash
# Sets up the system of the normal image.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# The newest packages. BUILD_DATE (build.sh) keeps this from being taken from a cache of another day.
apt-get update
apt-get upgrade --yes --no-install-recommends -o Dpkg::Options::=--force-confold
apt-get clean

# Only the desktop image needs these (Dockerfile.desktop copies them again)
rm -rf /etc/X11/xorg.conf /etc/systemd/system/futrou-desktop.service /etc/xdg/xfce4 /usr/local/bin/futrou-session \
    /usr/share/backgrounds/futrou.png /opt/futrou/install/desktop.sh /opt/futrou/install/trim.sh
/opt/futrou/install/permissions.sh

# The usual names of the version managers are links to them
ln -s node-vm /bin/nvm
ln -s bun-vm /bin/bvm
ln -s go-vm /bin/gvm
ln -s ruby-vm /bin/rbenv
ln -s python-vm /bin/pvm

sed -i "s|^PRETTY_NAME=.*|PRETTY_NAME=\"Futrou Serverlet/Ubuntu $SERVERLET_IMAGE_VERSION\"|" /etc/os-release

# Login shells do not inherit the environment of the container
printf '%s="%s"\n' SERVERLET_IMAGE "$SERVERLET_IMAGE" SERVERLET_IMAGE_VERSION "$SERVERLET_IMAGE_VERSION" >> /etc/environment

# The default user, with sudo without a password (/etc/sudoers.d/serverlet)
if id ubuntu >/dev/null 2>&1; then userdel --remove ubuntu; fi
useradd --create-home --uid 1000 --user-group --shell /bin/bash serverlet
chown serverlet:serverlet /srv
# Docker without sudo
usermod --append --groups docker serverlet

# A container has no kernel modules of its own to load
systemctl mask systemd-modules-load.service
# Ubuntu's colourful prompt for root too (useradd gave serverlet its copy)
install -m 644 /etc/skel/.bashrc /root/.bashrc

# A tmpfs on /tmp cannot be mounted in an unprivileged container
systemctl mask tmp.mount
# The base image forbids packages to start their services; a server should start them
rm -f /usr/sbin/policy-rc.d
# Not needed to run: a process manager of the base image that nothing uses, debugging and test tools of containerd
# and Docker, translations of the core tools, and what apt and dpkg keep about earlier installs
rm -f /usr/bin/pebble /usr/bin/ctr /usr/bin/containerd-stress /usr/libexec/docker/cli-plugins/docker-trust
rm -rf /usr/share/coreutils/locales /usr/share/info/* /var/lib/apt/lists/* /var/cache/apt/* /var/cache/debconf/*-old \
    /var/lib/dpkg/*-old

rm -rf /var/log/* /tmp/* /var/tmp/* /root/.bash_history
