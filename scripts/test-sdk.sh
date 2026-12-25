#!/bin/sh
# Only unpack the locally built archive after checking its structure and hashes.
set -eu
output=$(CDPATH= cd "$1" && pwd)
version=$2
host=$3
bash "$(dirname "$0")/moi-sdk.sh" verify "$output" "$version" "$host"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sdk="$work/installed SDK"
mkdir "$sdk"
case "$host" in
    windows-*) unzip -q "$output/moi-$version-$host.zip" -d "$sdk" ;;
    *) tar -xzf "$output/moi-$version-$host.tar.gz" -C "$sdk" ;;
esac
test -s "$sdk/moi/manifest.yaml"
test -s "$sdk/moi/bin/moil-dist/$version/manifest.yaml"
test ! -e "$sdk/moi/manifest.json"
test ! -e "$sdk/moi/bin/moil-dist/$version/manifest.json"
cd "$work"
unset MOIL MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT MOIL_REGISTRY
PATH="$sdk/moi/bin:$PATH"
export PATH
test "$(moil --version | tr -d '\r')" = "moil $version"
case "$host" in
    windows-*)
        # The commands below use only literal arguments.
        client() { MSYS2_ARG_CONV_EXCL='*' cmd.exe /d /c "mpkg.cmd $*"; } ;;
    *) client() { mpkg "$@"; } ;;
esac
client new sdk-example
cd sdk-example
client check --locked --offline
grep -Fq 'rootPackage: "sdk_example"' mpkg.yaml
client metadata --format-version 1 >metadata.yaml
grep -Fq 'id: "sdk_example"' metadata.yaml
client build --plan >plan.yaml
grep -Fq '  - - "build"' plan.yaml
client build --release
client run
cat >Main.moi <<'MOI'
package sdk_example
import moilang.library.core.Some
import moilang.library.core.Option
import moilang.library.collections.map.HashMap
func main(): int {
    let answer: Option<int> = Some(42)
    let values = HashMap<int, int>((key: int) -> key)
    values.put(1, answer.valueOr(0))
    return values.get(1,0)
}
MOI
status=0
client run || status=$?
test "$status" = 42
echo "SDK smoke passed on $host"
