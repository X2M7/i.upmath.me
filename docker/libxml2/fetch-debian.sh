#!/bin/sh
set -eu
export LC_ALL=C
version=2.12.7+dfsg+really2.9.14-2.1+deb13u3
mkdir -p /inputs/debian /out
sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/debian.sources
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential debhelper pkg-config liblzma-dev rename zlib1g-dev patch xz-utils
cd /inputs/debian
apt-get source --download-only "libxml2=$version"
cd /tmp
apt-get download "libxml2=$version"
dpkg-deb -x ./libxml2_*.deb /tmp/xml-baseline
lib=$(find /tmp/xml-baseline/usr/lib -type f -name 'libxml2.so.2.*')
test -f "$lib"
cp "$lib" /out/baseline-libxml2.so
rm -rf /tmp/xml-baseline /tmp/libxml2_*.deb /var/lib/apt/lists/*
