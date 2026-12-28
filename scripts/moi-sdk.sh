#!/usr/bin/env bash
# Host operations unavailable to the bootstrap VM: process execution, file
# enumeration, archive codecs and bulk hashing. Moi owns the format and layout.
set -euo pipefail
export LC_ALL=C TZ=UTC
root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
absolute() { (CDPATH= cd "$1" && pwd); }
die() { echo "moi-sdk: $*" >&2; exit 1; }
[ "$#" -ge 3 ] || die 'pack DIR VERSION HOST STAGE MPKG | verify DIR VERSION HOST | index DIR VERSION [HOST...]'
action=$1
version=$3
mkdir -p "$2"
out=$(absolute "$2")
shift 3
if [ "$action" = pack ]; then
    [ "$#" = 3 ] || die 'expected HOST STAGE MPKG'
    stage=$(absolute "$2")
    repo=$(absolute "$3")
    cli="$stage/moil"
    [ ! -f "$stage/moil.exe" ] || cli="$stage/moil.exe"
else
    cli=$(command -v "${MOIL:-moil}") || die 'set MOIL to a compatible compiler'
    case "$cli" in /*|?:/*) ;; *) cli="$PWD/$cli" ;; esac
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
compiler=$(absolute "${MOIL_REPO:-$root/build/moil}")
revision=$(git -C "$compiler" rev-parse HEAD)
pin=$(cat "$root/mpkg.revision")
library="$compiler/bootstrap/library"
properties=moilang.properties
# Package the metadata tracked by the pinned compiler, including old releases.
if ! git -C "$compiler" ls-files --error-unmatch "bootstrap/library/$properties" >/dev/null 2>&1; then
    properties=moislang.properties
fi
libVersion=$(sed -n 's/^project.version *= *//p' "$library/$properties")
cd "$work"
export TEMP="$(pwd -W 2>/dev/null || pwd -P)"
export TMP="$TEMP" TMPDIR="$work"
unset MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT
git -C "$compiler" ls-files -- 'bootstrap/library/*.moi' "bootstrap/library/$properties" |
    sed 's|^bootstrap/library/||' | sort > sources
"$cli" build "$root/sdk/Main.moi" -o sdk.mlbc
tool() { "$cli" sdk.mlbc run "$1" "$version" "$host" "$revision" "$pin" "$libVersion"; }
if command -v sha256sum >/dev/null; then sha=(sha256sum); else sha=(shasum -a 256); fi
digest() { "${sha[@]}" < "$1" | cut -c1-64; }
hashList() { xargs -n 128 "${sha[@]}" < "$1" | sed 's/ \*/  /'; }
layoutForHost() {
    name=$(tool layout | tr -d '\r')
    prefix="bin/moil-dist/$version"
    core=moil-core
    case "$host" in windows-*) core=moil-core.exe ;; esac
    sort layout >expected
    [ -z "$(sort -f expected | uniq -di)" ] || die 'case collision'
}
assemble() {
    [ "$(git -C "$repo" rev-parse HEAD)" = "$pin" ] || die 'unexpected mpkg revision'
    mkdir client tree
    git -C "$repo" archive "$pin" | tar -xf - -C client
    (cd client && "$cli" build Main.moi -o mpkg.mlbc)
    cp "$root/sdk.md" README.md
    for item in LICENSE NOTICE supported-subset.md known-limitations.md; do cp "$stage/$item" .; done
    mkdir -p tree/moi/bin tree/moi/doc/mpkg tree/moi/libexec/mpkg
    cp VERSION README.md LICENSE NOTICE supported-subset.md known-limitations.md tree/moi/
    cp client/LICENSE client/NOTICE client/README.md tree/moi/doc/mpkg/
    cp client/mpkg.mlbc tree/moi/libexec/mpkg/
    if [ "$core" = moil-core.exe ]; then
        cp "$stage/moil.exe" "$stage/moil.ps1" "$root/mpkg.cmd" tree/moi/bin/
        cp client/mpkg.ps1 tree/moi/libexec/mpkg/
    else
        cp "$stage/moil" "$root/mpkg" tree/moi/bin/
        chmod 755 tree/moi/bin/moil tree/moi/bin/mpkg
    fi
    payload="$stage/moil-dist/$version"
    mkdir -p "tree/moi/$prefix/library"
    cp "$payload/$core" "tree/moi/$prefix/"
    digest "$payload/$core" >core-sha
    # Import the execution capability list from the standalone CLI stage.
    { echo '{'; sed -n '/^  "directIntrinsics": {$/,/^  },$/p' "$payload/manifest.json" | sed 's/^  },$/  }/'; echo '}'; } >stage-input
    (cd "$library" && hashList "$work/sources") >library-hashes
    (cd "$payload/library" && hashList "$work/sources") | cmp library-hashes -
    (cd "$payload/library" && tar -cf - -T "$work/sources") | tar -xf - -C "tree/moi/$prefix/library"
    tool compiler
    cp compiler.yaml "tree/moi/$prefix/manifest.yaml"
    (cd tree/moi && hashList "$work/expected") >hashes
    tool manifest
    cp manifest.yaml tree/moi/
    (
        cd tree
        git init -q
        # Git applies checkout filters on archive as well as add. Keep LF
        # and binary payloads byte-identical even on a Windows Git install.
        git config --local core.autocrlf false
        printf '* -text\n' >.git/info/attributes
        git add -f -- moi
        if [ "$core" = moil-core ]; then
            git update-index --chmod=+x moi/bin/moil moi/bin/mpkg "moi/$prefix/$core"
        fi
        tree=$(git write-tree)
        if [ "$core" = moil-core.exe ]; then
            git archive --mtime=2000-01-01T00:00:00Z --format=zip "$tree"
        else
            git -c tar.umask=0022 archive --mtime=2000-01-01T00:00:00Z --format=tar "$tree" | gzip -n
        fi
    ) >"$name"
    printf '%s  %s\n' "$(digest "$name")" "$name" >"$name.sha256"
}
verify() {
    local archive="$1/$name" target
    target="$work/unpack-$host"
    mkdir "$target"
    size=$(wc -c < "$archive" | tr -d ' ')
    [ "$size" -le 134217728 ] || die 'oversized archive'
    shaValue=$(digest "$archive")
    printf '%s  %s\n' "$shaValue" "$name" | cmp "$archive.sha256" - || die 'archive checksum mismatch'
    { sed 's|^|moi/|' expected; echo moi/manifest.yaml; } | sort >members
    if [ "$core" = moil-core.exe ]; then
        unzip -Z1 "$archive" >paths
        unzip -Z -l "$archive" >types
        if grep -q '^l' types; then die 'ZIP symlink'; fi
    else
        tar -tzf "$archive" >paths
        tar -tvzf "$archive" >types
        if grep -q '^[^-d]' types; then die 'nonregular tar entry'; fi
    fi
    # Allow only the generated files and their parent directories.
    awk -F/ '{p=""; for(i=1;i<NF;i++){p=p $i "/"; print p}}' members | sort -u >dirs
    cat members dirs | sort >all
    sort paths | cmp all - || die 'unexpected archive entries'
    if [ "$core" = moil-core.exe ]; then unzip -q "$archive" -d "$target"
    else
        for item in bin/moil bin/mpkg "$prefix/$core"; do
            # Inspect stored mode bits even on hosts that cannot represent
            # POSIX modes on the extracted filesystem.
            awk -v file="moi/$item" '$NF == file && $1 ~ /^-..x..x..x/ { found=1 }
                END { exit !found }' types || die 'missing executable permission'
        done
        tar -xzf "$archive" -C "$target"
    fi
    cmp VERSION "$target/moi/VERSION"
    (cd "$target/moi" && hashList "$work/expected") >hashes
    tool manifest
    cmp manifest.yaml "$target/moi/manifest.yaml" || die 'SDK inventory mismatch'
    (cd "$library" && hashList "$work/sources") >library-hashes
    (cd "$target/moi/$prefix/library" && hashList "$work/sources") | cmp library-hashes -
    grep -Fxq "compilerSha256: \"$(digest "$target/moi/$prefix/$core")\"" "$target/moi/$prefix/manifest.yaml" || die 'compiler mismatch'
    printf '%s %s %s\n' "$host" "$shaValue" "$size" >>archives
    echo "$name $shaValue"
}
case "$action" in
    pack) host=$1; layoutForHost; assemble; verify "$work"
          cp "$name" "$name.sha256" "$out/" ;;
    verify) [ "$#" = 1 ] || die 'expected one host'
            host=$1; layoutForHost; verify "$out"; exit 0 ;;
    index) if [ "$#" = 0 ]; then set -- $("$cli" sdk.mlbc run hosts | tr -d '\r'); fi
           for host in "$@"; do layoutForHost; verify "$out"; done ;;
    *) die 'unknown action' ;;
esac
tool index
catalog="moi-$version.yaml"
cp catalog.yaml "$out/$catalog"
printf '%s  %s\n' "$(digest catalog.yaml)" "$catalog" >"$out/$catalog.sha256"
