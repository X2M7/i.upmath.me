#!/bin/sh
set -eu
printf '%s\n' 'deb-src [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/upmath-xorg-source.list
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential dpkg-dev debhelper x11proto-dev zlib1g-dev pkgconf xutils-dev xfonts-utils libx11-dev
install -d /work/font /work/render /out
cd /work/font
apt-get source libfontenc=1:1.1.10-1
cd /work/render
apt-get source libxrender=1:0.9.13-1
rm /etc/apt/sources.list.d/upmath-xorg-source.list
rm -rf /var/lib/apt/lists/*
