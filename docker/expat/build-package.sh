#!/bin/sh
set -eu
cd /work/expat-2.11.0

patch --binary --batch --forward -F 0 -p1 -i /work/CVE-2026-137992.patch
cat > /tmp/upmath-expat-changelog <<'EOF'
expat (2.11.0-2+upmath1) trixie; urgency=high

  * Rebuild Debian source for trixie and apply upstream CVE-2026-137992 fix.

 -- UpMath Maintainers <maintainers@example.invalid>  Sat, 19 Dec 2026 16:00:00 +0000

EOF
cat debian/changelog >> /tmp/upmath-expat-changelog
mv /tmp/upmath-expat-changelog debian/changelog
dpkg-buildpackage -B -us -uc
make -C build check
arch=$(dpkg-architecture -qDEB_HOST_ARCH)
deb="/work/libexpat1_2.11.0-2+upmath1_${arch}.deb"
test "$(dpkg-deb -f "$deb" Package)" = libexpat1
test "$(dpkg-deb -f "$deb" Architecture)" = "$arch"
test "$(dpkg-deb -f "$deb" Version)" = 2.11.0-2+upmath1
install -m 0644 "$deb" /out/libexpat1-patched.deb
cd /out
sha256sum libexpat1-patched.deb > libexpat1-patched.sha256
