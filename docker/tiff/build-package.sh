#!/bin/sh
set -eu
cd /work/tiff-4.7.2
cat > /tmp/upmath-tiff-changelog <<'EOF'
tiff (4.7.2-1+upmath1) trixie; urgency=high

  * Rebuild the CVE-2026-52490 fixed Debian source for trixie.

 -- UpMath Maintainers <maintainers@example.invalid>  Sat, 19 Dec 2026 16:00:00 +0000

EOF
cat debian/changelog >> /tmp/upmath-tiff-changelog
mv /tmp/upmath-tiff-changelog debian/changelog
DEB_BUILD_OPTIONS="parallel=4" dpkg-buildpackage -B -us -uc
arch=$(dpkg-architecture -qDEB_HOST_ARCH)
deb="/work/libtiff6_4.7.2-1+upmath1_${arch}.deb"
test "$(dpkg-deb -f "$deb" Package)" = libtiff6
test "$(dpkg-deb -f "$deb" Architecture)" = "$arch"
test "$(dpkg-deb -f "$deb" Version)" = 4.7.2-1+upmath1
install -m 0644 "$deb" /out/libtiff6-patched.deb
cd /out
sha256sum libtiff6-patched.deb > libtiff6-patched.sha256
