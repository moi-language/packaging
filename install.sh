#!/bin/sh
# Usage: sh install.sh ARCHIVE TRUSTED_SHA256 [PREFIX]
set -eu
archive=${1:?Pass the SDK tar.gz and its trusted SHA-256}
expected=${2:?Missing trusted SHA-256}
prefix=${3:-"$HOME/.local/moi"}
case "$prefix" in /*) ;; *) echo 'Use an absolute SDK prefix' >&2; exit 1;; esac
if [ -e "$prefix" ] || [ -L "$prefix" ]; then echo "Choose a new directory: $prefix" >&2; exit 1; fi
mkdir -p "$(dirname "$prefix")"
stage=$(mktemp -d "$(dirname "$prefix")/.moi-sdk.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
cp "$archive" "$stage/sdk.tar.gz"
if command -v sha256sum >/dev/null; then sum=$(sha256sum < "$stage/sdk.tar.gz")
else sum=$(shasum -a 256 < "$stage/sdk.tar.gz"); fi
[ "${sum%% *}" = "$expected" ] || { echo 'SDK SHA-256 mismatch' >&2; exit 1; }
tar -tzf "$stage/sdk.tar.gz" > "$stage/files"
awk '/^moi\// && !/(^|\/)\.\.(\/|$)/ {next} {exit 1}' "$stage/files"
tar -tvzf "$stage/sdk.tar.gz" > "$stage/modes"
awk '!/^[-d]/ {exit 1}' "$stage/modes"
tar -xzf "$stage/sdk.tar.gz" -C "$stage"
test -s "$stage/moi/manifest.yaml"
version=$(cat "$stage/moi/VERSION")
case "$version" in moi[0-9]*) ;; *) echo 'Invalid SDK version' >&2; exit 1;; esac
case "$version" in *[!A-Za-z0-9.-]*) exit 1;; esac
payload="$stage/moi/bin/moil-dist/${version#moi}"
test -s "$payload/manifest.yaml"
test -x "$payload/moil-core"
properties="$payload/library/moilang.properties"
if [ ! -e "$properties" ]; then properties="$payload/library/moislang.properties"; fi
test -f "$properties" && test -s "$properties" || exit 1
test -x "$stage/moi/bin/moil"
test -x "$stage/moi/bin/mpkg"
test -s "$stage/moi/libexec/mpkg/mpkg.mlbc"
mv "$stage/moi" "$prefix"
printf 'Installed SDK. Add %s/bin to PATH.\n' "$prefix"
