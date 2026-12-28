#!/usr/bin/env bash
# Input is a verified, extracted Moi SDK. Run on the target host.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
sdk=$(cd "$1" && pwd)
version=$2
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-preview\.[0-9]+)?$ ]]
mkdir -p "$3"
out=$(cd "$3" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
test "$(cat "$sdk/VERSION")" = "moi$version"
test -x "$sdk/bin/moil" && test -x "$sdk/bin/mpkg"
case "$(uname -s)-$(uname -m)" in
  Darwin-*)
    arch=$(uname -m)
    # Encode major/minor/patch/preview into Apple's 4.2.2 numeric fields.
    # Slot 999 follows all previews, matching the MSI release ordering.
    build=$(awk -F '[-.]' '{
        slot = NF == 3 ? 999 : $5
        if ($1 > 9 || $2 > 99 || $3 > 99 || (NF > 3 && slot >= 999)) exit 1
        first = 1 + $1 * 1000 + $2 * 10 + int($3 / 10)
        if (first > 9999) exit 1
        printf "%d.%d.%d", first, ($3 % 10) * 10 + int(slot / 100), slot % 100
    }' <<< "$version") || { echo "Unsupported macOS build version $version" >&2; exit 1; }
    app=Moilang.app/Contents
    mkdir -p "$app/MacOS" "$app/Resources"
    cp -R "$sdk" "$app/Resources/moi"
    cp "$root/scripts/install-desktop.sh" "$app/Resources/"
    cat > "$app/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.moislang.sdk</string>
<key>CFBundleIconFile</key><string>Moi.icns</string>
<key>CFBundleName</key><string>Moilang</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>Moilang</string>
<key>CFBundleShortVersionString</key><string>${version%%-*}</string>
<key>CFBundleVersion</key><string>$build</string>
<key>CFBundleGetInfoString</key><string>Moilang SDK $version</string>
<key>MoilangSDKVersion</key><string>$version</string>
<key>LSUIElement</key><true/>
</dict></plist>
EOF
    cat > "$app/MacOS/Moilang" <<'EOF'
#!/bin/sh
set -eu
resources=$(CDPATH= cd "$(dirname "$0")/../Resources" && pwd)
if [ "$#" -eq 0 ]; then exec /usr/bin/open -a Terminal "$resources/Moilang.command"; fi
case "$1" in
  install) exec /bin/sh "$resources/install-desktop.sh" "$resources/moi" ;;
  mpkg|moil) tool=$1; shift; exec "$resources/moi/bin/$tool" "$@" ;;
  *) exec "$resources/moi/bin/moil" "$@" ;;
esac
EOF
    cat > "$app/Resources/Moilang.command" <<'EOF'
#!/bin/sh
set -eu
resources=$(CDPATH= cd "$(dirname "$0")" && pwd)
export PATH="$resources/moi/bin:$resources:$PATH"
cd "$HOME"
echo "Using SDK from $resources"
moil --version
if [ -f "$HOME/.local/share/moilang/VERSION" ]; then
    echo "Installed SDK: $(sed 's/^moi//' "$HOME/.local/share/moilang/VERSION")"
fi
echo 'To install or update both commands for your user, run moilang-install.'
echo 'Type moil --help or mpkg --help to get started.'
exec /bin/zsh -f -i
EOF
    cat > "$app/Resources/moilang-install" <<'EOF'
#!/bin/sh
resources=$(CDPATH= cd "$(dirname "$0")" && pwd)
exec /bin/sh "$resources/install-desktop.sh" "$resources/moi"
EOF
    chmod 755 "$app/Resources/moilang-install"
    chmod 755 "$app/MacOS/Moilang" "$app/Resources/Moilang.command"
    swift "$root/macos/Artwork.swift" "$root/macos/mark.svg" "$version"
    iconutil -c icns Moi.iconset -o Moi.icns
    cp Moi.icns "$app/Resources/"
    tiffutil -cathidpicheck Background.png Background@2x.png -out Background.tiff
    plutil -lint "$app/Info.plist"
    test "$("$app/MacOS/Moilang" moil --version)" = "moil $version"
    "$app/MacOS/Moilang" mpkg --help
    python3 -m venv tools
    tools/bin/python -m pip install --disable-pip-version-check --only-binary=:all: \
      --require-hashes -r "$root/macos/requirements.txt"
    image="$out/Moilang-$version-macOS-$arch.dmg"
    tools/bin/dmgbuild -s "$root/macos/layout.py" "Moilang $version" "$image"
    hdiutil verify "$image"
    mkdir mount
    hdiutil attach -readonly -nobrowse -mountpoint "$PWD/mount" "$image"
    trap 'hdiutil detach "$PWD/mount"; rm -rf "$work"' EXIT
    tools/bin/python "$root/macos/verify.py" mount "$version" "$build"
    if [[ -x "$sdk/bin/moi-foreign" ]]; then
        mounted="mount/$app/Resources/moi"
        for item in manifest.yaml bin/moi-foreign libexec/mpkg/native-install doc/foreign.md doc/templates.md doc/pointers.md; do
            cmp "$sdk/$item" "$mounted/$item"
        done
        test -x "$mounted/bin/moi-foreign"
        test -x "$mounted/libexec/mpkg/native-install"
        echo "PASS mounted native SDK and reference documents"
    fi
    test "$("mount/$app/MacOS/Moilang" moil --version)" = "moil $version"
    "mount/$app/MacOS/Moilang" mpkg --help
    sh "$root/scripts/test-desktop.sh" "$version" "$PWD/mount/$app/MacOS/Moilang"
    hdiutil detach "$PWD/mount"
    trap 'rm -rf "$work"' EXIT
    ;;
  Linux-x86_64)
    mkdir AppDir
    cp -R "$sdk" AppDir/moi
    cp "$root/scripts/install-desktop.sh" AppDir/
    cat > AppDir/AppRun <<'EOF'
#!/bin/sh
set -eu
case "${1:-}" in
  install) exec /bin/sh "$APPDIR/install-desktop.sh" "$APPDIR/moi" ;;
  mpkg|moil) tool=$1; shift ;;
  '') echo 'Usage: Moilang.AppImage {install|moil|mpkg} [arguments...]'; exit 0 ;;
  *) tool=moil ;;
esac
exec "$APPDIR/moi/bin/$tool" "$@"
EOF
    chmod 755 AppDir/AppRun
    cat > AppDir/moilang.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Moilang
Exec=AppRun
Icon=moilang
Categories=Development;
Terminal=true
EOF
    cat > AppDir/moilang.svg <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#10344a"/><path d="M14 48V16L32 36L50 16V48" fill="none" stroke="#60ebc6" stroke-width="7"/></svg>
EOF
    ln -s moilang.svg AppDir/.DirIcon
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 -H 'Accept: application/octet-stream' \
      https://api.github.com/repos/AppImage/type2-runtime/releases/assets/657374641 -o runtime
    echo '617aa77314d57c8b8e4fae9c3f0b35af7b30d5529cb69e98f64f92510ed98a46  runtime' | sha256sum -c -
    mksquashfs AppDir filesystem -root-owned -noappend -comp gzip
    image="$out/Moilang-$version-linux-x86_64.AppImage"
    cat runtime filesystem > "$image"
    chmod 755 "$image"
    test "$("$image" --appimage-extract-and-run moil --version)" = "moil $version"
    "$image" --appimage-extract-and-run mpkg --help
    sh "$root/scripts/test-desktop.sh" "$version" "$image" --appimage-extract-and-run
    ;;
  *) echo 'Unsupported desktop host' >&2; exit 1 ;;
esac
