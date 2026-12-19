#!/bin/sh
set -eu

# Both targets use the same frozen package database; do not mix annual releases.
repo=https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2025/tlnet-final
installer_sha512=a307d7d11bcbd1f054ad0b0d476f7f12bc1a40d07445020edef8713b44453831d18a2f1722c3d2b0ea2e4fe6c06183a79d1c4049495113f412a9f5a570a8614d
case "${1:-}" in
    amd64) platform=x86_64-linux ;;
    arm64) platform=aarch64-linux ;;
    *) echo "Unsupported TeX Live architecture: ${1:-unset}" >&2; exit 1 ;;
esac
profile=$2
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
curl --fail --silent --show-error --location --retry 3 \
    --proto '=https' --proto-redir '=https' \
    "$repo/install-tl-unx.tar.gz" -o install-tl.tar.gz
printf '%s  %s\n' "$installer_sha512" install-tl.tar.gz | sha512sum -c -
mkdir installer
tar -xzf install-tl.tar.gz --strip-components=1 -C installer
{ cat "$profile"; printf '\nbinary_%s 1\n' "$platform"; } > install.profile
# Only the requested platform may be used; never copy amd64 binaries into arm64.
installer/install-tl -profile install.profile -repository "$repo" -verify-downloads
bin=/usr/local/texlive/2025/bin/$platform
"$bin/tlmgr" --repository "$repo" --verify-repo=all install esvect
install -d /opt/texlive
ln -s "$bin" /opt/texlive/bin
