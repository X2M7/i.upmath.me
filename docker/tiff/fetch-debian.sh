#!/bin/sh
set -eu
# Add only a signed source index. Build dependencies remain Debian 13 binaries.
printf '%s\n' 'deb-src [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/upmath-tiff-source.list
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential dpkg-dev
apt-get build-dep -y --no-install-recommends tiff=4.7.2-1
install -d /work /out
cd /work
apt-get source tiff=4.7.2-1
test -d tiff-4.7.2/libtiff
rm /etc/apt/sources.list.d/upmath-tiff-source.list
rm -rf /var/lib/apt/lists/*
