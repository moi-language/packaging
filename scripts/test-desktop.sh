#!/bin/sh
# Exercise the installed commands with no compiler or SDK on the original PATH.
set -eu
version=$1
shift
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/user home" PATH=/usr/bin:/bin
unset MOIL MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT
mkdir "$HOME"
"$@" install
export PATH="$HOME/.local/bin:$PATH"
cd "$HOME"
test "$(moil --version)" = "moil $version"
mpkg new sample
cd sample
cat > Main.moi <<'MOI'
package sample
import moilang.library.core.Some
import moilang.library.core.Option
func main(): int {
    let value: Option<int> = Some(42)
    return value.valueOr(0)
}
MOI
mpkg check --locked --offline
rc=0
mpkg run --locked --offline || rc=$?
test "$rc" = 42
# Reinstalling the same release must succeed without replacing user data.
dest="$HOME/.local/share/moilang"
echo keep > "$dest/local-file"
"$@" install
test "$(cat "$dest/local-file")" = keep
# Exercise the upgrade via the packaged entry point with a legacy SDK layout.
setVersion() {
    mv "$dest/bin/moil-dist/$1" "$dest/bin/moil-dist/$2"
    echo "moi$2" > "$dest/VERSION"
    printf 'kind: sdk\nversion: "%s"\n' "$2" > "$dest/manifest.yaml"
}
setVersion "$version" 999.0.0
if "$@" install; then exit 1; fi
test "$(cat "$dest/local-file")" = keep
old=0.0.0-preview.0
setVersion 999.0.0 "$old"
"$@" install
test "$(moil --version)" = "moil $version"
test "$(cat "$dest-$old."*/moi/local-file)" = keep
test ! -e "$dest/local-file"
# Reject an unrelated command even when both SDK versions match.
echo '# custom' >> "$HOME/.local/bin/mpkg"
if "$@" install; then exit 1; fi
grep -Fxq '# custom' "$HOME/.local/bin/mpkg"
mpkg --help >/dev/null
echo 'PASS installed desktop SDK'
