#!/bin/sh
# Only unpack the locally built archive after checking its structure and hashes.
set -eu
scripts=$(CDPATH= cd "$(dirname "$0")" && pwd)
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
client --help >help.txt
grep -Fq "login | whoami | logout" help.txt
case "$host" in windows-*) ;; *) bash "$scripts/test-session.sh" "$sdk/moi" ;; esac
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
# A legacy compiler archive can still be checked independently of MON.
if [ -f "${MOIL_REPO:-.}/bootstrap/src/project/MonSource.moi" ]; then
    mkdir -p provider/math
    properties=moilang.properties
    if [ ! -f "$sdk/moi/bin/moil-dist/$version/library/$properties" ]; then properties=moislang.properties; fi
    # The compiler discovers libs/mon.lock through the project manifest.
    test -s "$properties"
    printf 'root.package=provider\n' > "provider/$properties"
    cat >provider/math/Answer.moi <<'MOI'
package provider.math
public class Answer {
    public constructor() {}
    public method value(): int { return 42 }
}
MOI
    printf 'package provider\nimport provider.math.Answer\nfunc main(): int { return 1 }\n' >provider/Exports.moi
    moil build provider/Exports.moi --emit-mon provider.math -o Answer.mlbc
    mv provider hidden
    printf 'package sdk_example\nimport provider.math.Answer\nfunc main(): int { return Answer().value() }\n' >Main.moi
    client install Answer.mon
    client install Answer.mon
    test "$(wc -l < libs/mon.lock)" -eq 1
    printf corrupt > Answer.mlbc
    if client install Answer.mon; then exit 1; fi
    rm Answer.mon Answer.mlbc
    status=0
    client run --locked --offline || status=$?
    test "$status" = 42
    # A modified installed dictionary must never fall back to source.
    pin=$(tr -d '\r\n' < libs/mon.lock)
    printf corrupt > "libs/$pin.mon"
    if client build --locked --offline >invalid.log 2>&1; then exit 1; fi
    grep -Fq MOIL6024 invalid.log
fi
echo "SDK smoke passed on $host"
