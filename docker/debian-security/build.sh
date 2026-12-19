#!/bin/sh
set -eu
. /inputs/versions.sh
arch=$(dpkg-architecture -qDEB_HOST_ARCH)
cd "/work/$folder"
if [ "$src" = libx11 ]; then
    patch --binary --batch --forward -F 0 -p1 -i /work/libx11-security.patch
fi
# Keep the fixed version and identify the separate stable-toolchain build.
outver="$ver+upmath1"
{
  printf '%s (%s) trixie; urgency=high\n\n' "$src" "$outver"
  printf '  * Build verified source and any approved fixes against trixie.\n\n'
  printf ' -- UpMath Maintainers <maintainers@example.invalid>  Sat, 19 Dec 2026 16:00:00 +0000\n\n'
  cat debian/changelog
} > /work/upmath-changelog
cp /work/upmath-changelog debian/changelog
if [ "$src" = acl ]; then
    # The upstream suite selects its unprivileged cases automatically.
    # BuildKit does not give root the host-level capabilities required by
    # upstream's root-device/permission tests.
    chown -R nobody:nogroup /work
    runuser -u nobody -- env DEB_BUILD_OPTIONS=parallel=4 dpkg-buildpackage -us -uc -b
else
    DEB_BUILD_OPTIONS=parallel=4 dpkg-buildpackage -us -uc -b
fi
for pkg in $packages; do
  want_arch=$arch
  case "$pkg" in libx11-data) want_arch=all ;; esac
  case "$pkg" in
    login) expected="1:4.16.0-2+really$outver" ;;
    bsdutils) expected="1:$outver" ;;
    *) expected="$outver" ;;
  esac
  deb="/work/${pkg}_${expected#*:}_${want_arch}.deb"
  test "$(dpkg-deb -f "$deb" Package)" = "$pkg"
  test "$(dpkg-deb -f "$deb" Architecture)" = "$want_arch"
  actual="$(dpkg-deb -f "$deb" Version)"
  if [ "$actual" != "$expected" ]; then
    printf 'Unexpected package version for %s: %s (wanted %s)\n' "$pkg" "$actual" "$expected" >&2
    exit 1
  fi
  install -m 0644 "$deb" "/out/$pkg.deb"
done
cd /out
sha256sum ./*.deb > packages.sha256
