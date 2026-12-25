#!/bin/bash
set -euo pipefail
image=$1
arch=$2
[[ "$(docker image inspect -f '{{.Os}}/{{.Architecture}}' "$image")" = "linux/$arch" ]]
c=$(docker run --pull never --detach --network none "$image")
cleanup() {
    local rc=$?
    if ((rc)); then docker logs "$c" || true; fi
    docker rm -f "$c" >/dev/null 2>&1 || true
}
trap cleanup EXIT

healthy=false
for ((i=0;i<75;i++)); do
    state=$(docker inspect --format '{{.State.Status}}/{{.State.Health.Status}}' "$c")
    if [[ "$state" == running/healthy ]]; then healthy=true; break; fi
    [[ "$state" == running/* ]] || break
    sleep 2
done
[[ "$healthy" == true ]]
# The isolated fixture contains no user input or credentials. Trace assertions
# so a failed package or linkage check is distinguishable from a render failure.
docker exec "$c" sh -exc '
    test "$(cat /proc/1/comm)" = tini
    test "$(/opt/texlive/bin/dvisvgm --version)" = "dvisvgm 3.7"
    test "$(dpkg-query -W -f="\${Version}" libxml2)" = "2.12.7+dfsg+really2.9.14-2.1+deb13u3+upmath2"
    test -z "$(dpkg --audit)"
    if command -v python3 >/dev/null; then exit 1; fi
    test "$(dpkg-query -W -f="\${Version}" libexpat1)" = "2.11.0-2+upmath1"
    ldd /usr/bin/rsvg-convert | grep -q "libexpat.so.1 => /"
    test "$(dpkg-query -W -f="\${Version}" libfontenc1)" = "1:1.1.10-1"
    test "$(dpkg-query -W -f="\${Version}" libxrender1)" = "1:0.9.13-1"
    test "$(dpkg-query -W -f="\${Version}" libtiff6)" = "4.7.2-1+upmath1"
    for p in libncursesw6 libtinfo6 ncurses-base ncurses-bin; do
        test "$(dpkg-query -W -f="\${Version}" "$p" )" = "6.6+20251231-1+upmath1"
    done
    infocmp rxvt-unicode >/dev/null
    infocmp rxvt-unicode-256color >/dev/null
    test "$(dpkg-query -W -f="\${Version}" libacl1)" = "2.4.0-1+upmath1"
    for p in libx11-6 libx11-data; do
        test "$(dpkg-query -W -f="\${Version}" "$p")" = "2:1.8.12-1+upmath1"
    done
    ldd /usr/bin/rsvg-convert | grep -q "libX11.so.6 => /"
    test "$(dpkg-query -W -f="\${Version}" libsqlite3-0)" = "3.55.0-1+upmath1"
    ldd /usr/lib/*/liblastlog2.so.2 | grep -q "libsqlite3.so.0 => /"
    for p in libblkid1 liblastlog2-2 libmount1 libsmartcols1 libuuid1 util-linux; do
        test "$(dpkg-query -W -f="\${Version}" "$p")" = "2.42.4-1+upmath1"
    done
    test "$(dpkg-query -W -f="\${Version}" bsdutils)" = "1:2.42.4-1+upmath1"
    test "$(dpkg-query -W -f="\${Version}" login)" = "1:4.16.0-2+really2.42.4-1+upmath1"
    test "$(nsenter --version)" = "nsenter from util-linux 2.42.4"
    findmnt --version >/dev/null
    if command -v mount >/dev/null || command -v umount >/dev/null; then exit 1; fi
    # Debian slim omits these specific non-runtime files. No checksum
    # mismatch or missing runtime path is expected or accepted.
    verification=$(dpkg -V libacl1 libx11-6 libx11-data libexpat1 libtiff6 libfontenc1 libxrender1 libsqlite3-0)
    while IFS= read -r line; do
        case "$line" in
            "") ;;
            "missing     /usr/share/doc/libacl1/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libacl1/changelog.gz"|\
            "missing     /usr/share/doc/libx11-6/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libx11-6/changelog.gz"|\
            "missing     /usr/share/lintian/overrides/libx11-6"|\
            "missing     /usr/share/doc/libx11-data/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libx11-data/changelog.gz"|\
            "missing     /usr/share/man/man5/Compose.5.gz"|\
            "missing     /usr/share/man/man5/XCompose.5.gz"|\
            "missing     /usr/share/doc/libexpat1/AUTHORS"|\
            "missing     /usr/share/doc/libexpat1/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libexpat1/changelog.gz"|\
            "missing     /usr/share/doc/libtiff6/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libtiff6/changelog.gz"|\
            "missing     /usr/share/doc/libfontenc1/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libfontenc1/changelog.gz"|\
            "missing     /usr/share/doc/libxrender1/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libxrender1/changelog.gz"|\
            "missing     /usr/share/doc/libsqlite3-0/README.Debian"|\
            "missing     /usr/share/doc/libsqlite3-0/changelog.Debian.gz"|\
            "missing     /usr/share/doc/libsqlite3-0/changelog.gz"|\
            "missing     /usr/share/doc/libsqlite3-0/changelog.html.gz") ;;
            *) printf "%s\n" "$line" >&2; exit 1 ;;
        esac
    done <<UPMATH_DPKG_VERIFICATION
$verification
UPMATH_DPKG_VERIFICATION
    # These findings originate in a source package but refer to programs
    # and modules that are not shipped in the final runtime image.
    test -z "$(find /usr /opt /var/www \( -type f -o -type l \) \( -name dpkg-source -o -name systemd-homed -o -name krb5kdc -o -name cupsd -o -path "*/cups/backend/ipp" -o -path "*/cups/backend/ipps" -o -path "*/Archive/Tar.pm" -o -path "*/Archive/Tar/*" \) -print)"
    if perl -MArchive::Tar -e 1 >/dev/null 2>&1; then exit 1; fi
    if command -v curl >/dev/null || php -m | grep -ixq curl; then exit 1; fi
    test -z "$(find /usr /opt /var/www \( -type f -o -type l \) \( -name curl -o -name "libcurl*.so*" \) -print)"
    test -z "$(find /usr /opt -type f -name "libxml2mod*" -print)"
    php -r "\$m = file_get_contents(\"/proc/self/maps\"); if (!str_contains(\$m, \"/libxml2.so.2.\")) exit(1);"
'
docker exec --user www-data "$c" php test/xml-functional.php
docker exec --user www-data "$c" php test/jpeg-smoke.php
docker exec "$c" chown www-data:www-data test/log test/result
docker exec --user www-data "$c" php test/autotest.php --svgo-only
docker exec "$c" node test/multiarch-render-smoke.mjs
docker exec "$c" node test/raster-render-smoke.mjs
docker exec "$c" node test/http-delivery-smoke.mjs
docker exec --user www-data "$c" php test/cache-fixture.php
docker exec "$c" node test/cache-contract-smoke.mjs http://127.0.0.1
docker stop --time 10 "$c" >/dev/null
[[ "$(docker inspect -f '{{.State.ExitCode}}' "$c")" = 0 ]]
