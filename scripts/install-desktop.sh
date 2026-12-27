#!/bin/sh
# Copy the SDK out of the mounted app before exposing either command.
set -eu
sdk=$1
case "$HOME" in /*) ;; *) echo 'An absolute HOME is required' >&2; exit 1 ;; esac
bin="$HOME/.local/bin"
dest="$HOME/.local/share/moilang"
for target in "$bin/moil" "$bin/mpkg" "$dest"; do
    if [ -e "$target" ] || [ -L "$target" ]; then
        echo "Refusing to replace $target" >&2
        exit 1
    fi
done
mkdir -p "$bin" "$HOME/.local/share"
stage=$(mktemp -d "$HOME/.local/share/.moilang.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
test -s "$sdk/manifest.yaml"
test -s "$sdk/libexec/mpkg/mpkg.mlbc"
test -s "$sdk/bin/moil-dist/$(sed 's/^moi//' "$sdk/VERSION")/library/moislang.properties"
cp -R "$sdk" "$stage/moi"
unset MOIL MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT
(
    cd "$stage"
    ./moi/bin/moil --version
    ./moi/bin/mpkg new sdk-check
    cd sdk-check
    printf '%s\n' 'package sdk_check' 'import moilang.library.core.Some' 'func main(): int { return Some(42).valueOr(0) }' > Main.moi
    ../moi/bin/mpkg check --locked --offline
)
# Resolve both entry points inside the SDK. A symlink to bin/mpkg alone
# would change the relative path used by the launcher to find its image.
for tool in moil mpkg; do
    printf '%s\n' '#!/bin/sh' 'exec "$HOME/.local/share/moilang/bin/'"$tool"'" "$@"' > "$stage/$tool"
    chmod 755 "$stage/$tool"
done
mkdir "$dest"
if ! cp -R "$stage/moi/." "$dest/" ||
   ! ln "$stage/moil" "$bin/moil" ||
   ! ln "$stage/mpkg" "$bin/mpkg"; then
    for tool in moil mpkg; do
        if [ "$bin/$tool" -ef "$stage/$tool" ]; then unlink "$bin/$tool"; fi
    done
    rm -rf "$dest"
    exit 1
fi
printf 'Installed moil and mpkg in %s\n' "$bin"
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo 'Add this line to your shell profile: export PATH="$HOME/.local/bin:$PATH"' ;;
esac
