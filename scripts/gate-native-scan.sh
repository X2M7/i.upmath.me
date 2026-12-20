#!/usr/bin/env bash
# Keep the raw scan intact. A reviewed exception is bound to the actual package
# and installed version verified by the same native job's runtime checks.
set -euo pipefail
dir=${1:?report directory required}
arch=${2:?architecture required}
commit=${3:?commit required}
case "$arch" in amd64|arm64) ;; *) exit 2 ;; esac
read -r image platform extra < "$dir/image-id.txt"
[[ $image =~ ^sha256:[0-9a-f]{64}$ && $platform == "linux/$arch" && -z $extra ]]
[[ $(cat "$dir/commit.txt") == "$commit" ]]
jq -e --arg image "$image" '
  .SchemaVersion == 2 and .Metadata.ImageID == $image
  and .Metadata.OS.Family == "debian"
  and (.Results | type == "array")
  and any(.Results[]; .Class == "os-pkgs" and .Type == "debian")
  and all(.Results[];
    type == "object" and ((.Vulnerabilities // []) | type == "array")
    and all(.Vulnerabilities[]?;
      (.VulnerabilityID | type == "string" and length > 0)
      and (.PkgName | type == "string" and length > 0)
      and (.InstalledVersion | type == "string" and length > 0)
      and (.Severity | IN("HIGH", "CRITICAL"))))
' "$dir/trivy.json" >/dev/null
jq '
def fixed_xml: .PkgName == "libxml2"
  and .InstalledVersion == "2.12.7+dfsg+really2.9.14-2.1+deb13u3+upmath2"
  and (.VulnerabilityID | IN("CVE-2026-6653","CVE-2026-74860","CVE-2026-86138",
                             "CVE-2026-86140","CVE-2026-86142","CVE-2026-86143","CVE-2026-86144"));
# Package builds retain their exact source versions and patch metadata.
# The native runtime verifier checks these same binary package versions.
def verified_backport:
  ((.VulnerabilityID | IN("CVE-2026-113351","CVE-2026-115506","CVE-2026-117610","CVE-2026-118370","CVE-2026-137992"))
    and .PkgName == "libexpat1" and .InstalledVersion == "2.11.0-2+upmath1")
  or (.VulnerabilityID == "CVE-2025-69720"
    and (.PkgName | IN("libncursesw6","libtinfo6","ncurses-base","ncurses-bin"))
    and .InstalledVersion == "6.6+20251231-1+upmath1")
  or (.VulnerabilityID == "CVE-2026-109908" and .PkgName == "libfontenc1" and .InstalledVersion == "1:1.1.10-1")
  or (.VulnerabilityID == "CVE-2026-88807" and .PkgName == "libxrender1" and .InstalledVersion == "1:0.9.13-1")
  or (.VulnerabilityID == "CVE-2026-52490" and .PkgName == "libtiff6" and .InstalledVersion == "4.7.2-1+upmath1")
  or (.VulnerabilityID == "CVE-2026-54369" and .PkgName == "libacl1" and .InstalledVersion == "2.4.0-1+upmath1")
  or (.VulnerabilityID == "CVE-2026-88806" and (.PkgName | IN("libx11-6","libx11-data")) and .InstalledVersion == "2:1.8.12-1+upmath1")
  or ((.VulnerabilityID | IN("CVE-2026-119373","CVE-2026-119374","CVE-2026-119379","CVE-2026-119586","CVE-2026-154739","CVE-2026-154740","CVE-2026-154741","CVE-2026-154742"))
    and .PkgName == "libsqlite3-0" and .InstalledVersion == "3.55.0-1+upmath1")
  or ((.VulnerabilityID | IN("CVE-2026-76642","CVE-2026-78408","CVE-2026-78409","CVE-2026-78410"))
    and (
      ((.PkgName | IN("libblkid1","liblastlog2-2","libmount1","libsmartcols1","libuuid1","util-linux"))
        and .InstalledVersion == "2.42.4-1+upmath1")
      or (.PkgName == "bsdutils" and .InstalledVersion == "1:2.42.4-1+upmath1")
      or (.PkgName == "login" and .InstalledVersion == "1:4.16.0-2+really2.42.4-1+upmath1")
    ));
def omitted_program:
  (.VulnerabilityID == "CVE-2026-91094" and .PkgName == "dpkg"
    and .InstalledVersion == "1.22.22")
  or (.VulnerabilityID == "CVE-2026-16742"
    and (.PkgName | IN("libsystemd0","libudev1","systemd-standalone-tmpfiles"))
    and .InstalledVersion == "257.13-1~deb13u1")
  or (.VulnerabilityID == "CVE-2026-137717"
    and (.PkgName | IN("libgssapi-krb5-2","libk5crypto3","libkrb5-3","libkrb5support0"))
    and .InstalledVersion == "1.21.3-5+deb13u2")
  or ((.VulnerabilityID | IN("CVE-2026-34980","CVE-2026-34990","CVE-2026-55453"))
    and .PkgName == "libcups2t64" and .InstalledVersion == "2.4.10-3+deb13u2")
  or (.VulnerabilityID == "CVE-2026-9538" and .PkgName == "perl-base"
    and .InstalledVersion == "5.40.1-6+deb13u1");
[
  .Results[] as $result
  | $result.Vulnerabilities[]? as $v
  | ($v | {VulnerabilityID, PkgName, InstalledVersion, Severity})
  + {disposition: (
      if $result.Class != "os-pkgs" or $result.Type != "debian" then "unresolved"
      elif ($v | fixed_xml) then "prior-libxml2-evidence"
      elif ($v | verified_backport) then "verified-source-build"
      elif ($v | omitted_program) then "component-absent-in-final-runtime"
      else "unresolved"
      end)}
] | unique' "$dir/trivy.json" > "$dir/dispositions.json"
jq '[.[] | select(.disposition == "unresolved")]' "$dir/dispositions.json" > "$dir/unresolved.json"
if ! jq -e 'length == 0' "$dir/unresolved.json" >/dev/null; then
  cat "$dir/unresolved.json"
  exit 1
fi
