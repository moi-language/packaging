#!/bin/sh
# Exercise the installed commands with no compiler or SDK on the original PATH.
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/user home" PATH=/usr/bin:/bin
unset MOIL MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT
mkdir "$HOME"
"$@" install
export PATH="$HOME/.local/bin:$PATH"
cd "$HOME"
moil --version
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
if "$@" install; then exit 1; fi
mpkg --help >/dev/null
echo 'PASS installed desktop SDK'
