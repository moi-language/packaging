# Moilang SDK

## Download moil and mpkg

Choose an installer from [GitHub Releases](https://github.com/moi-language/sdk/releases).
The [installation guide](desktop.md) covers Windows MSI and WinGet,
Moilang.app on a macOS disk image, and Linux AppImage. Each contains the full SDK.

An hourly check selects a missing version from published Moil releases with a Linux ARM64 SDK. All six platform jobs must pass before publication. Existing releases are skipped.

Maintainers can run the **Moilang desktop downloads** workflow on main
with the SDK version from a published Moil release. It verifies GitHub
asset digests, tests both commands and publishes the native downloads.

## Install a packaged SDK archive

Choose a matching SDK archive and obtain its SHA-256 from a trusted source.
Run `sh install.sh "$archive" "$sha256" "$HOME/.local/moi"` for a tar.gz
or `.\install.ps1 -Archive $archive -Sha256 $sha256 -Prefix "$HOME\.local\moi"`
for a Windows ZIP. The optional prefix must be a new absolute directory.
The installer verifies the archive before extracting it. Add the installed
`bin` directory to PATH and check `moil --version` and `mpkg --help`.
To upgrade, choose another directory and switch PATH after checking it.

## Overview

This repository owns the SDK builder, YAML manifests, mpkg launchers,
compiler launcher templates, MSI definition and winget manifests.
See [SDK usage](sdk.md) and [the format](FORMAT.md).

Use Git checkouts of [Moil](https://github.com/moi-language/moil) and
[mpkg](https://github.com/moi-language/mpkg). The compiler checkout supplies
the library and revision for the manifest. The SDK client is pinned in
`mpkg.revision`. Set `MOIL_REPO` to the compiler checkout, or use
`build/moil`. The caller provides a staged compiler for the target host
with its matching library, launcher, license, notice and compiler inventory.

```sh
git clone https://github.com/moi-language/moil build/moil
git -C build/moil checkout --detach "$(cat moil.revision)"
git clone https://github.com/moi-language/mpkg build/mpkg
git -C build/mpkg checkout --detach "$(cat mpkg.revision)"
export MOIL="$PWD/dist/stage/moil"
"$MOIL" run sdk/Tests.moi
bash scripts/moi-sdk.sh pack dist "$version" "$host" dist/stage build/mpkg
sh scripts/test-sdk.sh dist "$version" "$host"
```

The Moil release jobs fetch a pinned checkout of this repository for the
matching stage. Use `scripts/download.sh compiler VERSION HOST SHA256`
or `scripts/download.sh sdk VERSION HOST SHA256` for a trusted artifact.
The independent bases `MOIL_DOWNLOAD_BASE` and `MOI_SDK_BASE` default to
the Moil release root for both CLI and SDK archives. Native installers are published in moi-language/sdk.
Override the latter for SDKs still attached to a compiler release.
Neither setting changes `MOIL_REGISTRY`. No DNS record is required.
