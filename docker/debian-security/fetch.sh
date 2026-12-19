#!/bin/sh
set -eu
. /inputs/versions.sh
# Enable only the sid source index. Use stable binaries for dependencies.
printf '%s\n' 'deb-src [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/upmath-backport-source.list
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential dpkg-dev
install -d /work /out
cd /work
apt-get source "$src=$ver"
test -r "$folder/debian/changelog"
if [ "$src" = util-linux ]; then
    # Adapt only the debhelper build tooling declarations to stable's version.
    # Keep source, hardening, and test rules; fail when upstream packaging changes.
    control="$folder/debian/control"
    test "$(grep -Fc 'debhelper (>= 14.1~)' "$control")" = 1
    test "$(grep -Fc 'debhelper-compat (= 14)' "$control")" = 1
    sed -i 's/debhelper (>= 14.1~)/debhelper (>= 13.24~)/;s/debhelper-compat (= 14)/debhelper-compat (= 13)/' "$control"
    apt-get build-dep -y --no-install-recommends "./$folder"
else
    apt-get build-dep -y --no-install-recommends "$src=$ver"
fi
if [ "$src" = libx11 ]; then
    apt-get install -y --no-install-recommends ca-certificates curl patch
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --retry 3 \
        https://gitlab.freedesktop.org/xorg/lib/libx11/-/commit/6d4432b13c0b3b6a644c13de9c793a14db48d545.patch \
        -o /work/libx11-security.patch
    printf '%s  %s\n' 'dd9ecf20d2ca40c7ec3d8cdf3727c729f9fae3b6cc010e9436f152ae7cd6da31' /work/libx11-security.patch | sha256sum -c -
fi
rm /etc/apt/sources.list.d/upmath-backport-source.list
rm -rf /var/lib/apt/lists/*
