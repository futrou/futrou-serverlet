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
# apt trusts every key of the file it is given, so only the pinned key is taken out of the download
gnupg="$(mktemp -d)"
curl --fail --location --silent --show-error https://packages.mozilla.org/apt/repo-signing-key.gpg -o "$gnupg/download"
gpg --homedir "$gnupg" --batch --quiet --import "$gnupg/download"
gpg --homedir "$gnupg" --batch --armor --export 35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3 \
    > /etc/apt/keyrings/packages.mozilla.org.asc
[[ -s /etc/apt/keyrings/packages.mozilla.org.asc ]]
gpgconf --homedir "$gnupg" --kill all
echo 'deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main' \
    > /etc/apt/sources.list.d/mozilla.list
# Only Firefox comes from Mozilla's repository, which may not add or replace any other package
printf 'Package: %s\nPin: origin packages.mozilla.org\nPin-Priority: %s\n\n' '*' -1 'firefox*' 1000 > /etc/apt/preferences.d/mozilla
apt-get update
apt-get install -y --no-install-recommends -o Dpkg::Options::=--force-confold \
    adwaita-icon-theme dbus-x11 elementary-xfce-icon-theme firefox fonts-dejavu fonts-noto-color-emoji \
    greybird-gtk-theme mousepad thunar x11-xserver-utils xfce4 xfce4-taskmanager xfce4-terminal xinit \
    xserver-xorg-core xserver-xorg-input-evdev xserver-xorg-video-fbdev
systemctl enable futrou-desktop.service
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/apt/* /tmp/* /var/tmp/* /root/.bash_history /home/serverlet/.bash_history
# Every machine makes its own ID when it starts (installing packages writes one)
: > /etc/machine-id
