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
jq '[
  .Results[] as $result
  | $result.Vulnerabilities[]? as $v
  | select((
    $result.Class == "os-pkgs" and $result.Type == "debian"
    and $v.PkgName == "libxml2"
    and $v.InstalledVersion == "2.12.7+dfsg+really2.9.14-2.1+deb13u3+upmath2"
    and (["CVE-2026-6653","CVE-2026-74860","CVE-2026-86138","CVE-2026-86140",
          "CVE-2026-86142","CVE-2026-86143","CVE-2026-86144"] | index($v.VulnerabilityID) != null)
  ) | not)
  | $v | {VulnerabilityID, PkgName, InstalledVersion, Severity}
] | unique' "$dir/trivy.json" > "$dir/unresolved.json"
if ! jq -e 'length == 0' "$dir/unresolved.json" >/dev/null; then
  cat "$dir/unresolved.json"
  exit 1
fi
