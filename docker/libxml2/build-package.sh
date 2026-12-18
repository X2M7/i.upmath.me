#!/bin/bash
set -euo pipefail
export LC_ALL=C
cd /inputs
sha256sum -c source.sha256
sha256sum -c patches.sha256
mkdir -p /work
cd /work
cp /inputs/debian/* ./
dpkg-source -x ./*.dsc src
cd src
patch --dry-run --batch --forward --fuzz=0 -p1 < /inputs/CVE-2026-6653-runtime.patch
cp /inputs/CVE-2026-6653-runtime.patch debian/patches/upmath-CVE-2026-6653.patch
printf '\n%s\n' 'upmath-CVE-2026-6653.patch' >> debian/patches/series
for id in 86140 74860 86138 86142 86143 86144; do
  f=CVE-2026-$id.patch
  cp /inputs/patches/$f debian/patches/upmath-$f
  echo upmath-$f >> debian/patches/series
done
cp -a . /work/strict-check
(cd /work/strict-check; for f in CVE-2026-6653 CVE-2026-86140 CVE-2026-74860 CVE-2026-86138 CVE-2026-86142 CVE-2026-86143 CVE-2026-86144; do patch --batch --forward --fuzz=0 -p1 < debian/patches/upmath-$f.patch; done)
rm -rf /work/strict-check
dpkg-source --before-build .
for id in 6653 86140 74860 86138 86142 86143 86144; do grep -qx upmath-CVE-2026-$id.patch .pc/applied-patches; done
version=$(dpkg-parsechangelog -SVersion)+upmath2
{
 printf 'libxml2 (%s) unstable; urgency=medium\n\n' "$version"
 printf '  * Local UpMath rebuild: port the Canonical noble-security runtime fix\n'
 printf '    for CVE-2026-6653, upstream 463bbeeca1805b5c4828f50d0fefc4eebaf620df.\n'
 printf '  * Backport CVE-2026-86140, 74860, 86138, 86142, 86143 and 86144.\n\n'
 printf ' -- UpMath local build <local-build@invalid.example>  Fri, 18 Dec 2026 00:00:00 +0000\n\n'
 cat debian/changelog
} > /work/changelog.new
mv /work/changelog.new debian/changelog
dpkg-buildpackage -B -us -uc --build-profiles=nopython
cd /work
arch=$(dpkg --print-architecture)
pkg=$(find . -maxdepth 1 -name "libxml2_*upmath2_${arch}.deb" -print)
test -f "$pkg"
dpkg-deb --field "$pkg" Package Version Architecture Depends
dpkg-deb -x "$pkg" /work/patched
lib=$(find /work/patched -type f -name 'libxml2.so.2.*' -print)
test -f "$lib"
normalize_exports() { readelf --dyn-syms --wide "$1" | awk '$7!="UND" && ($5=="GLOBAL" || $5=="WEAK") {print $4,$8}' | sort -u; }
readelf -d "$lib" | grep -E 'SONAME.*libxml2.so.2'
normalize_exports /out/baseline-libxml2.so > /out/baseline-exports.txt
normalize_exports "$lib" > /out/patched-exports.txt
diff -u /out/baseline-exports.txt /out/patched-exports.txt
cp "$pkg" /out/libxml2-patched.deb
sha256sum /out/libxml2-patched.deb
