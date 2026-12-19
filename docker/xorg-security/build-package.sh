#!/bin/sh
set -eu
arch=$(dpkg-architecture -qDEB_HOST_ARCH)
build() (
    cd "$1"
    dpkg-buildpackage -B -us -uc
    deb="../${2}_${3#*:}_${arch}.deb"
    test "$(dpkg-deb -f "$deb" Package)" = "$2"
    test "$(dpkg-deb -f "$deb" Architecture)" = "$arch"
    test "$(dpkg-deb -f "$deb" Version)" = "$3"
    install -m 0644 "$deb" "/out/$2-rebuilt.deb"
)
build /work/font/libfontenc-1.1.10 libfontenc1 1:1.1.10-1
build /work/render/libxrender-0.9.13 libxrender1 1:0.9.13-1
cd /out
sha256sum libfontenc1-rebuilt.deb libxrender1-rebuilt.deb > xorg-packages.sha256
