#!/bin/bash
# Xfce on Xorg. Firefox comes from Mozilla's repository, because Ubuntu's package is a snap.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

/opt/futrou/install/permissions.sh
# Copying src/ again replaced /etc/environment, which system.sh had added these to
printf '%s="%s"\n' SERVERLET_IMAGE "$SERVERLET_IMAGE" SERVERLET_IMAGE_VERSION "$SERVERLET_IMAGE_VERSION" >> /etc/environment
chmod 755 /usr/local/bin/futrou-session
chmod -R a+rX /usr/share/backgrounds /etc/xdg
chown -R root:root /usr/local/bin /usr/share/backgrounds
# The packages keep the configuration files that src/ brought

apt-get update
apt-get upgrade -y --no-install-recommends -o Dpkg::Options::=--force-confold
apt-get install -y --no-install-recommends gnupg
install -d -m 755 /etc/apt/keyrings
curl --fail --location --silent --show-error https://packages.mozilla.org/apt/repo-signing-key.gpg \
    -o /etc/apt/keyrings/packages.mozilla.org.asc
gpg --show-keys --with-colons /etc/apt/keyrings/packages.mozilla.org.asc \
    | grep -q '^fpr:::::::::35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3:'
echo 'deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main' \
    > /etc/apt/sources.list.d/mozilla.list
printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' > /etc/apt/preferences.d/mozilla
apt-get update
apt-get install -y --no-install-recommends -o Dpkg::Options::=--force-confold \
    adwaita-icon-theme dbus-x11 elementary-xfce-icon-theme firefox fonts-dejavu fonts-noto-color-emoji \
    greybird-gtk-theme mousepad thunar x11-xserver-utils xfce4 xfce4-taskmanager xfce4-terminal xinit \
    xserver-xorg-core xserver-xorg-input-evdev xserver-xorg-video-fbdev
systemctl enable futrou-desktop.service
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/apt/* /tmp/* /var/tmp/* /root/.bash_history
