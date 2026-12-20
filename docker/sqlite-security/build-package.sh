#!/bin/sh
set -eu
cd /work/sqlite3-3.55.0
# Debian 13 ships Tcl 8.6; omit the ancillary Tcl 9.1 module, not SQLite
# library features or the upstream regression run. Only libsqlite3-0 ships.
grep -Fx 'TCLV_SECONDARY = 9.1' debian/rules
grep -F 'tcl8.6-dev, tcl9.1-dev,' debian/control
sed -i 's/, tcl9\.1-dev,/,/' debian/control
sed -i 's/^TCLV_SECONDARY = 9\.1$/TCLV_SECONDARY =/; /TCLV_SECONDARY).*install-tcl DESTDIR=/d' debian/rules
if grep -F 'TCLV_SECONDARY) install-tcl' debian/rules; then exit 1; fi
# Debian raises SQLITE_MAX_DEFAULT_PAGE_SIZE from 8 KiB to 32 KiB.
# Keep the upstream io-5.5 assertion enabled with the Debian-specific value.
grep -F "+# define SQLITE_MAX_DEFAULT_PAGE_SIZE 32768" debian/patches/31-increase_SQLITE_MAX_DEFAULT_PAGE_SIZE_to_32k.patch
test "$(grep -Ec "^[[:space:]]*[{][}][[:space:]]+16384[[:space:]]+8192$" test/io.test)" = 1
sed -i -E "s/^([[:space:]]*[{][}][[:space:]]+16384[[:space:]]+)8192$/\1 16384/" test/io.test
test "$(grep -Ec "^[[:space:]]*[{][}][[:space:]]+16384[[:space:]]+16384$" test/io.test)" = 1

# Apply the CNA-referenced upstream fixes, restricted to production sources.
# The 154741 hunk updates the identical callback logic on the 3.55.0 base;
# only its preimage differs from upstream trunk.
(cd /inputs && sha256sum -c fts5-security.sha256)
for fix in /inputs/01-fts5-154739.patch /inputs/02-fts5-154740-154742.patch /inputs/03-fts5-154741.patch; do
    patch --batch --forward --fuzz=0 -p1 < "$fix"
done
# Update the existing error-message assertions to the new upstream spelling.
test "$(grep -hEoc '[{]no such cursor: [0-9]+[}]' ext/fts5/test/fts5aux.test ext/fts5/test/fts5misc.test | awk '{n+=$1} END {print n}')" = 8
sed -i -E 's/[{]no such cursor: [0-9]+[}]/{no such cursor}/g' ext/fts5/test/fts5aux.test ext/fts5/test/fts5misc.test
{ cat <<'UPMATH_CHANGELOG'
sqlite3 (3.55.0-1+upmath1) unstable; urgency=high

  * Backport upstream FTS5 fixes for CVE-2026-154739 through CVE-2026-154742.

 -- UpMath Rebuild <upmath@localhost>  Sun, 20 Dec 2026 00:00:00 +0000

UPMATH_CHANGELOG
  cat debian/changelog
} > debian/changelog.upmath
mv debian/changelog.upmath debian/changelog

DEB_BUILD_OPTIONS=parallel=4 dpkg-buildpackage -B -us -uc
chown -R nobody:nogroup .
su -s /bin/sh nobody -c "make -j4 -C debian/8.6 quicktest"

arch=$(dpkg-architecture -qDEB_HOST_ARCH)
deb="/work/libsqlite3-0_3.55.0-1+upmath1_${arch}.deb"
test "$(dpkg-deb -f "$deb" Package)" = libsqlite3-0
test "$(dpkg-deb -f "$deb" Architecture)" = "$arch"
test "$(dpkg-deb -f "$deb" Version)" = 3.55.0-1+upmath1
install -m 0644 "$deb" /out/libsqlite3-0-rebuilt.deb
cd /out
sha256sum libsqlite3-0-rebuilt.deb > sqlite-package.sha256
