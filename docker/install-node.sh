#!/bin/sh
set -eu
version=24.24.0
case "${1:-}" in
    arm64) platform=arm64; hash=1d72b6c0f94bed300f455af7a57c373b1b899cf6768c51176b336a200db5de31 ;;
    amd64) platform=x64; hash=e18f625c59096773a08eabc889e41a9b44a265478ca3ad36441b66f8216dde17 ;;
    *) echo 'Unsupported Node.js architecture' >&2; exit 1 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
archive="node-v$version-linux-$platform"
curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
    "https://nodejs.org/dist/v$version/$archive.tar.xz" -o node.tar.xz
printf '%s  %s\n' "$hash" node.tar.xz | sha256sum -c -
mkdir /opt/node
tar -xJf node.tar.xz --strip-components=1 -C /opt/node
test "$(/opt/node/bin/node --version)" = "v$version"
