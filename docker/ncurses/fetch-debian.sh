#!/bin/sh
set -eu
printf '%s\n' 'deb-src [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/upmath-ncurses-source.list
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential dpkg-dev
apt-get build-dep -y --no-install-recommends ncurses=6.6+20251231-1
install -d /work /out
cd /work
apt-get source ncurses=6.6+20251231-1
test -d ncurses-6.6+20251231/ncurses
rm /etc/apt/sources.list.d/upmath-ncurses-source.list
rm -rf /var/lib/apt/lists/*
