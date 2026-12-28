#!/usr/bin/env bash
# Inputs: verified preview.14 SDK, versioned compiler output, new SDK path.
# The bytecode client stays pinned until it can be built with fixed arrays.
set -euo pipefail
export LC_ALL=C
unset MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT
root=$(cd "$(dirname "$0")/.." && pwd)
repo=$(cd "${MOIL_REPO:?set MOIL_REPO}" && pwd)
pkg=$(cd "${MPKG_REPO:?set MPKG_REPO}" && pwd)
base=$(cd "$1" && pwd)
compiler=$(cd "$2" && pwd)
version=${MOIL_BUILD_VERSION:?set MOIL_BUILD_VERSION}
[[ $(uname -sm) == "Darwin arm64" && $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-preview\.[0-9]+)?$ ]]
[[ $("$compiler/moil-core" --version) == "moil $version" ]]
[[ $(cat "$base/VERSION") == moi0.1.0-preview.14 ]]
pin=$(cat "$root/mpkg.revision")
grep -Fxq "mpkgRevision: \"$pin\"" "$base/manifest.yaml"
echo '19eb4d989d43c3112263f962afb0757cfb2fbcdc512c43d6f7e7e6693931248d  libexec/mpkg/mpkg.mlbc' | (cd "$base" && shasum -a 256 -c -)
builtFrom=$(cat "$compiler/compiler.revision")
revision=$(git -C "$repo" rev-parse --verify "${MOIL_REVISION:-HEAD}^{commit}")
nativeRevision=$(git -C "$pkg" rev-parse HEAD)
git -C "$repo" diff --quiet "$builtFrom" "$revision" -- bootstrap
[[ ! -e $3 && ! -L $3 ]]
mkdir -p "$(dirname "$3")"
out=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
work=$(mktemp -d "$(dirname "$out")/stage.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir source client source/packaging
git -C "$repo" archive "$revision" bootstrap scripts tools/foreign docs/roadmap LICENSE NOTICE | tar -xf - -C source
git -C "$pkg" archive "$nativeRevision" native-install README.md LICENSE NOTICE | tar -xf - -C client
cp "$root/moil.sh" source/packaging/
host=darwin-aarch64
library=$(sed -n 's/^project.version *= *//p' source/bootstrap/library/moislang.properties)
python3 source/scripts/stage_cli.py "$compiler/moil-core" moi/bin "$version" "$host"
payload=moi/bin/moil-dist/$version
mkdir -p "$payload/bootstrap" moi/libexec/mpkg moi/doc/mpkg
cp -R source/bootstrap/runtime source/bootstrap/runtime-modules.list "$payload/bootstrap/"
cp "$base/libexec/mpkg/mpkg.mlbc" moi/libexec/mpkg/
cp source/LICENSE source/NOTICE moi/
cp source/docs/roadmap/subset.md moi/supported-subset.md
cp source/docs/roadmap/maturity.md moi/known-limitations.md
cp "$root/sdk.md" moi/README.md
cp client/LICENSE client/NOTICE client/README.md moi/doc/mpkg/
cp source/tools/foreign/README.md moi/doc/foreign.md
for doc in source/tools/foreign/*.md; do
    if [[ $doc != */README.md ]]; then cp "$doc" moi/doc/; fi
done
install -m 755 "$root/mpkg" moi/bin/mpkg
echo "moi$version" >moi/VERSION
echo "$nativeRevision" >moi/libexec/mpkg/native-install.revision
# Use the independently installed compiler for both companion executables.
for pair in source/tools/foreign:bin/moi-foreign client/native-install:libexec/mpkg/native-install; do
    moi/bin/moil build "${pair%:*}/Main.moi" --emit-asm aarch64-apple-darwin -o tool.s
    clang -arch arm64 tool.s -o "moi/${pair#*:}"
done
"$base/bin/moil" build "$root/sdk/Main.moi" -o sdk.mlbc
tool() { "$base/bin/moil" sdk.mlbc run "$1" "$version" "$host" "$revision" "$pin" "$library"; }
hashTree() {
    find . -type f -print | sed 's|^\./||' | sort | xargs -n 128 shasum -a 256
}
shasum -a 256 < "$payload/moil-core" | cut -c1-64 >core-sha
{ echo '{'; sed -n '/^  "directIntrinsics": {$/,/^  },$/p' "$payload/manifest.json" | sed 's/^  },$/  }/'; echo '}'; } >stage-input
(cd "$payload/library" && hashTree) >library-hashes
tool compiler
mv compiler.yaml "$payload/manifest.yaml"
unlink "$payload/manifest.json"
(cd moi && hashTree) >hashes
tool manifest
mv manifest.yaml moi/
(cd moi && shasum -a 256 -c ../hashes >/dev/null)
moi/bin/mpkg --help >/dev/null
mv moi "$out"
echo "Staged $version at $out"
