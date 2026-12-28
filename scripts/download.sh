#!/usr/bin/env bash
# The two origins can be mirrored independently. Verify the digest supplied
# by the caller before making the artifact available.
set -euo pipefail
case "$1" in
    compiler) name=moil; base=${MOIL_DOWNLOAD_BASE:-https://github.com/moi-language/moil/releases/download} ;;
    sdk) name=moi; base=${MOI_SDK_BASE:-https://github.com/moi-language/moil/releases/download} ;;
    *) exit 2 ;;
esac
version=$2
platform=$3
digest=$4
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?$ && $digest =~ ^[0-9a-f]{64}$ ]]
case "$platform" in
    windows-x86_64|windows-aarch64) suffix=zip ;;
    linux-aarch64|linux-x86_64|darwin-x86_64|darwin-aarch64) suffix=tar.gz ;;
    *) exit 2 ;;
esac
file="$name-$version-$platform.$suffix"
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl -q --proto '=https' --proto-redir '=https' -fsSL "${base%/}/v$version/$file" -o "$tmp"
echo "$digest  $tmp" | sha256sum -c -
mv "$tmp" "$file"
