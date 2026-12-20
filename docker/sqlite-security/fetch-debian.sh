#!/bin/sh
set -eu
printf '%s\n' 'deb-src [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/upmath-sqlite-source.list
apt-get -o APT::Update::Error-Mode=any update
apt-get install -y --no-install-recommends build-essential dpkg-dev debhelper autoconf libtool automake pkgconf chrpath lynx libreadline-dev tcl8.6-dev libtommath-dev libicu-dev
install -d /work /out
cd /work
apt-get source sqlite3=3.55.0-1
rm /etc/apt/sources.list.d/upmath-sqlite-source.list
rm -rf /var/lib/apt/lists/*
