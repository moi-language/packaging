## Moi SDK format v1

The CLI workflow also builds a full development kit. Pick the SDK for the
machine running the tools, independently of any code generation target.
The existing `moil-*` archives and installer paths remain available.

The [Go download catalog](https://go.dev/dl/?mode=json) groups files by
version and reports OS, architecture, size, kind and SHA-256. Its
[installation guide](https://go.dev/doc/install) uses a fresh tree and a
single bin directory on PATH. Moi uses those conventions with the existing
Moil host names. Go also defines a [module ZIP protocol](https://go.dev/ref/mod#zip-files).
SDK archives are separate from the [mpkg source and lock format](https://github.com/moi-language/moil/blob/master/docs/package-registry.md).

| File | Contents |
| --- | --- |
| `moi-<version>-windows-<arch>.zip` | Windows x86_64 or aarch64 SDK |
| `moi-<version>-darwin-<arch>.tar.gz` | macOS x86_64 or aarch64 SDK |
| `moi-<version>-linux-aarch64.tar.gz` | Linux ARM64 SDK |
| `moi-<version>-linux-x86_64.tar.gz` | Linux x86_64 SDK |
| `moi-<version>.yaml` | SDK download catalog for this release |
| `<filename>.sha256` | Lowercase digest, two spaces, basename and LF for each SDK and the catalog |

Download the catalog and the matching file from the same release.
Compare the file size in bytes and SHA-256 with a trusted catalog before
extracting. In the download directory run `sha256sum -c <filename>.sha256`
on Linux or `shasum -a 256 -c <filename>.sha256` on macOS. On Windows use
`Get-FileHash -Algorithm SHA256 .\<filename>`. A checksum supplied by the
same untrusted party cannot authenticate a download. These preview files
carry no signature or independent bootstrap trust claim.

The catalog has `formatVersion: 1`, `version`, `prerelease`, `moilRevision`,
`mpkgRevision`, `libraryVersion` and a `files` sequence. Each record has
`filename`, `kind` (`sdk`), `os`, `arch`, `size` and `sha256`. Select one
exact OS/architecture pair. A release catalog requires all six SDKs from
the same revision pair and library version. A local build can list fewer.

### Archive contents

Each SDK has one root named `moi`. Extract into a fresh directory, then
follow the [included quick start](sdk.md). Switch versions
by selecting another bin directory. Avoid overlaying an older installation.

| Path below `moi/` | Contract |
| --- | --- |
| `VERSION` | `moi` followed by the version and LF |
| `bin/` | `moil` and `mpkg` launchers, with Windows extensions where applicable |
| `bin/moil-dist/<version>/` | Compiler, library and `manifest.yaml` with source hashes and direct intrinsic calls |
| `libexec/mpkg/` | Moi VM image built from the pinned Git snapshot and the Windows host adapter where applicable |
| `manifest.yaml` | Version 1 SDK identity, host, component revisions, library version and SHA-256 by relative path for every other file |
| `doc/mpkg/` | Client documentation, license and notice |
| Root documents | Quick start, supported subset, limitations, license and notice |

The Moi client owns dependency decisions and emits ordered argument vectors
as YAML. The POSIX host starts each command using Bash. Windows uses
the pinned PowerShell driver with RemoteSigned requested for its child
process. The VM supports one local registry writer. The native client
remains separate. The archive writer fixes order, modes, timestamps and
ownership. Byte equality applies to the same input bytes and compression
implementation. As discussed in [Go's reproducibility report](https://go.dev/blog/rebuild),
reproducing the entire compiler from source is a separate test.

### Local build and verification

Start with a [pinned client checkout](https://github.com/moi-language/moil/blob/master/docs/package-registry.md) and a matching
standalone CLI archive extracted under `dist/stage`, including its license,
notice, subset and limitations. The [Moi tool](sdk/Main.moi)
reads the standalone capability list and emits YAML for both inventories
and the catalog. [Format.moi](sdk/Format.moi) defines the
layout, host names and validation rules. The [host script](scripts/moi-sdk.sh)
enumerates files, invokes the compiler, uses Git archive with a fixed mtime,
gzip, tar and unzip, and runs sha256sum or shasum. Use a Git version with
`git archive --mtime` support and run from a Moil checkout.

```sh
version=0.0.0-dev
host=linux-x86_64
export MOIL="$PWD/dist/stage/moil"
"$MOIL" run sdk/Tests.moi
bash scripts/moi-sdk.sh pack dist "$version" "$host" dist/stage build/mpkg-client
bash scripts/moi-sdk.sh verify dist "$version" "$host"
sh scripts/test-sdk.sh dist "$version" "$host"
```

`pack` writes a single-host catalog. After collecting multiple archives
and sidecars, run `bash scripts/moi-sdk.sh index dist "$version"`.
Only local subset builds should append `linux-x86_64 windows-x86_64`
or another explicit list. CI verifies the full matrix before publication.
The [format tests](sdk/Tests.moi) exercise names, hosts, YAML
structure and invalid file records. Verification compares the archive and
all file hashes against the current checkout and the regenerated inventory.
The [smoke test](scripts/test-sdk.sh) runs the extracted tools in a
temporary directory. Run verification only on trusted build artifacts.
