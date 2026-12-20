#!/bin/sh
set -eu
cd /work/ncurses-6.6+20251231
cat > /tmp/upmath-ncurses-changelog <<'EOF'
ncurses (6.6+20251231-1+upmath1) trixie; urgency=high

  * Rebuild the CVE-2025-69720 fixed Debian source for trixie.

 -- UpMath Maintainers <maintainers@example.invalid>  Sat, 19 Dec 2026 16:00:00 +0000

EOF
cat debian/changelog >> /tmp/upmath-ncurses-changelog
mv /tmp/upmath-ncurses-changelog debian/changelog
# Debian's rule sets TERMINFO but a root invocation can ignore that variable.
# Pass the intended staged output directory explicitly without dropping entries.
test "$(grep -Fc '$(tempdir)/usr/bin/tic -x debian/' debian/rules)" = 1
sed -i 's@/usr/bin/tic -x debian/@/usr/bin/tic -x -o "$(fulltempdir)/usr/share/terminfo" debian/@' debian/rules
DEB_BUILD_OPTIONS="parallel=4" dpkg-buildpackage -us -uc -b
arch=$(dpkg-architecture -qDEB_HOST_ARCH)
for pkg in libncursesw6 libtinfo6 ncurses-base ncurses-bin; do
  case "$pkg" in ncurses-base) expected=all ;; *) expected=$arch ;; esac
  deb="/work/${pkg}_6.6+20251231-1+upmath1_${expected}.deb"
  test "$(dpkg-deb -f "$deb" Package)" = "$pkg"
  test "$(dpkg-deb -f "$deb" Architecture)" = "$expected"
  test "$(dpkg-deb -f "$deb" Version)" = 6.6+20251231-1+upmath1
  install -m 0644 "$deb" "/out/$pkg.deb"
done
cd /out
sha256sum libncursesw6.deb libtinfo6.deb ncurses-base.deb ncurses-bin.deb > ncurses.sha256
