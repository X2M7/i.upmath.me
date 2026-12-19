#!/bin/sh
set -eu

# Authenticate source via Debian's archive keyring. Do not import sid binaries.
printf '%s\n' 'deb-src [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/upmath-expat-source.list
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential dpkg-dev debhelper docbook-to-man docbook2x ca-certificates curl patch
install -d /work /out
cd /work
apt-get source expat=2.11.0-2
test -d expat-2.11.0/expat/lib
curl --fail --show-error --silent --location --proto '=https' --proto-redir '=https' --retry 3 \
    https://github.com/libexpat/libexpat/commit/ae1ada35c87169f48202ac37b007c27c92cc5a61.patch \
    -o CVE-2026-137992.patch
printf '%s  %s\n' '55350bc82eeb09b0626bda68f590ebdeafc271b064b947e7cbd40e4924df2351' CVE-2026-137992.patch | sha256sum -c -
rm /etc/apt/sources.list.d/upmath-expat-source.list
rm -rf /var/lib/apt/lists/*
