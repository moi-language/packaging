#!/bin/sh
# Install from the mounted image. Both stable launchers share one SDK directory.
set -eu
sdk=$1
fail() { echo "$*" >&2; exit 1; }
case "$HOME" in /*) ;; *) fail 'An absolute HOME is required' ;; esac
bin="$HOME/.local/bin"
dest="$HOME/.local/share/moilang"
mkdir -p "$bin" "$HOME/.local/share"
lock="$dest.installing"
mkdir "$lock" || fail "Cannot lock $lock. Check for an installation in progress."
stage=
backup=
cleanup() {
    if [ -n "$backup" ] && [ -d "$backup/moi" ] && [ ! -e "$dest" ]; then
        mv "$backup/moi" "$dest" || echo "Previous SDK preserved at $backup/moi" >&2
    fi
    if [ -n "$stage" ]; then rm -rf "$stage"; fi
    rmdir "$lock"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
stage=$(mktemp -d "$HOME/.local/share/.moilang.XXXXXXXX")
sdkVersion() {
    value=$(sed 's/^moi//' "$1/VERSION")
    printf '%s\n' "$value" | awk 'NR != 1 || !/^[0-9]+\.[0-9]+\.[0-9]+(-preview\.[0-9]+)?$/ {exit 1}' || return 1
    properties="$1/bin/moil-dist/$value/library/moilang.properties"
    if [ ! -e "$properties" ]; then properties="$1/bin/moil-dist/$value/library/moislang.properties"; fi
    grep -Fxq "moi$value" "$1/VERSION" &&
        grep -Fxq "version: \"$value\"" "$1/manifest.yaml" &&
        grep -Fxq 'kind: sdk' "$1/manifest.yaml" &&
        test -s "$1/libexec/mpkg/mpkg.mlbc" &&
        test -f "$properties" && test -s "$properties" &&
        printf '%s\n' "$value"
}
version=$(sdkVersion "$sdk") || fail "Invalid SDK at $sdk"
for tool in moil mpkg; do
    printf '%s\n' '#!/bin/sh' 'exec "$HOME/.local/share/moilang/bin/'"$tool"'" "$@"' > "$stage/$tool"
    chmod 755 "$stage/$tool"
done
previous=
if [ -e "$dest" ] || [ -L "$dest" ]; then
    [ -d "$dest" ] && [ ! -L "$dest" ] || fail "Refusing to replace $dest"
    previous=$(sdkVersion "$dest") || fail "Unrecognized SDK at $dest"
    for tool in moil mpkg; do
        [ -f "$bin/$tool" ] && [ ! -L "$bin/$tool" ] && [ -x "$bin/$tool" ] &&
            cmp -s "$stage/$tool" "$bin/$tool" || fail "Unmanaged launcher at $bin/$tool"
    done
    # Numeric components, with the final release after every preview of its patch.
    awk -v old="$previous" -v new="$version" 'BEGIN {
        a = split(old, x, /[-.]/)
        b = split(new, y, /[-.]/)
        for (i = 1; i <= 3; i++) if (x[i]+0 != y[i]+0) exit (x[i]+0 > y[i]+0)
        if (a != b) exit (a == 3)
        exit (x[5]+0 > y[5]+0)
    }' || fail "Refusing to downgrade $previous to $version"
    echo "Detected Moilang SDK $previous at $dest"
else
    for tool in moil mpkg; do
        if [ -e "$bin/$tool" ] || [ -L "$bin/$tool" ]; then fail "Refusing to replace $bin/$tool"; fi
    done
fi

unset MOIL MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT
if [ "$previous" = "$version" ]; then
    test "$("$dest/bin/moil" --version)" = "moil $version" || fail "Installed compiler version mismatch"
    "$dest/bin/mpkg" --help >/dev/null
    echo "Moilang SDK $version is already installed"
    exit 0
fi
cp -R "$sdk" "$stage/moi"
(
    cd "$stage"
    test "$(./moi/bin/moil --version)" = "moil $version" || fail "Compiler version mismatch"
    ./moi/bin/mpkg new sdk-check
    cd sdk-check
    printf '%s\n' 'package sdk_check' 'import moilang.library.core.Some' 'func main(): int { return Some(42).valueOr(0) }' > Main.moi
    ../moi/bin/mpkg check --locked --offline
)
if [ -n "$previous" ]; then
    backup=$(mktemp -d "$dest-$previous.XXXXXXXX")
    echo "Previous SDK backup: $backup/moi"
    mv "$dest" "$backup/moi"
    mv "$stage/moi" "$dest"
else
    mv "$stage/moi" "$dest"
    if ! ln "$stage/moil" "$bin/moil" || ! ln "$stage/mpkg" "$bin/mpkg"; then
        for tool in moil mpkg; do
            if [ "$bin/$tool" -ef "$stage/$tool" ]; then unlink "$bin/$tool"; fi
        done
        mv "$dest" "$stage/moi"
        exit 1
    fi
fi
printf 'Installed Moilang SDK %s (moil and mpkg) in %s\n' "$version" "$bin"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo 'Add this line to your shell profile: export PATH="$HOME/.local/bin:$PATH"' ;;
esac
