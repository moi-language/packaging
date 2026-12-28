#!/usr/bin/env bash
# Build a versioned native compiler from a clean Moi source revision.
set -euo pipefail
: "${MOIL_REPO:?set MOIL_REPO to a checkout of moislang/moil}"
: "${MOIL_SEED:?set MOIL_SEED to an absolute native compiler path}"
: "${MOIL_BUILD_VERSION:?set the requested SDK version}"
version=$MOIL_BUILD_VERSION
[[ $(uname -sm) == "Darwin arm64" && $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-preview\.[0-9]+)?$ ]]
[[ $MOIL_SEED = /* && -x $MOIL_SEED ]]
mkdir -p "$1"
out=$(cd "$1" && pwd)
repo=$(cd "$MOIL_REPO" && pwd)
revision=$(git -C "$repo" rev-parse HEAD)
work=$(mktemp -d "$out/compiler.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
git -C "$repo" archive "$revision" bootstrap | tar -xf - -C "$work"
cd "$work"
export MOIL_RUNTIME_ROOT="$work" MOIL_LIBRARY_ROOT="$work/bootstrap/library"
sed "s/0\.0\.0-dev/$version/" bootstrap/src/app/CliVersion.moi > versioned
mv versioned bootstrap/src/app/CliVersion.moi
{
    printf 'package mois.compiler\nimport moilang.library.io.Console\nimport moilang.library.runtime.Runtime\n\n'
    awk -F'|' '$3 == "native" || $4 == "native" { print $1 }' bootstrap/compiler-modules.list |
    while read -r source; do sed '/^package /d; /^import /d' "$source"; done
} > compiler.moi
MOIS_NATIVE_SELF_BUILD=1 "$MOIL_SEED" compiler.moi compiler.s native
as -arch arm64 compiler.s -o compiler.o
sdk=$(xcrun --show-sdk-version)
ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" -lSystem -e _main compiler.o -o moil-core
test "$(./moil-core --version)" = "moil $version"
MOIS_NATIVE_SELF_BUILD=1 ./moil-core compiler.moi repeat.s native
cmp compiler.s repeat.s
shasum -a 256 compiler.s
echo "$revision" > "$out/compiler.revision"
mv moil-core "$out/moil-core"
