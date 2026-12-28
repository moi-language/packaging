# Moilang SDK downloads

Each installer includes both `moil` and `mpkg`. Choose one download for your machine.
Compare the SHA-256 with `SHA256SUMS` (`SHA256SUMS-desktop` for preview.15) before opening it. The preview packages
are unsigned and the macOS application is not notarized.

## GitHub sign-in

Run `mpkg login` and enter the displayed code at https://github.com/login/device.
Use `mpkg whoami` to verify your account in another terminal. The official registry
session lasts up to 24 hours. Run `mpkg logout` to revoke it. Package search
works without signing in. Windows uses owner-only NTFS permissions.

## Windows

Open the x64 or arm64 MSI, then start a new terminal. The installer adds
`C:\Program Files\Moilang\SDK\bin` to the machine PATH. If a previous compiler
is first on PATH, check `where.exe moil`.

Older releases used `C:\Program Files\Moislang\SDK\bin`. The SDK keeps its original WinGet identifier for upgrades.
For WinGet, download the matching `Moislang.SDK-x64.yaml` or
`Moislang.SDK-arm64.yaml` from this release. With local manifests enabled, run
`winget install --manifest .\Moislang.SDK-x64.yaml` (substitute arm64 on ARM).
WinGet fetches the MSI and checks its digest. Local manifest support requires
administrator approval. See [Microsoft's instructions](https://learn.microsoft.com/windows/package-manager/winget/install).
These manifests work independently of the community catalog.

## macOS

Open the DMG for Apple Silicon (arm64) or Intel (x86_64). Eject older
images first. The volume name includes the SDK version. Drag `Moilang.app`
to Applications. Open it to start Terminal with the two commands available.
Run `moilang-install` in that window to install both commands for your user.
You can also use `/Applications/Moilang.app/Contents/MacOS/Moilang install`
from a regular terminal.

## Linux x86_64 and ARM64

Download the AppImage into an empty folder. Run the following commands there.

```sh
chmod +x Moilang-*.AppImage
./Moilang-*.AppImage install
./Moilang-*.AppImage moil --version
./Moilang-*.AppImage mpkg --help
```

On systems without FUSE, insert `--appimage-extract-and-run` immediately
after the AppImage filename. The current working directory is preserved.

## Using the installed SDK on macOS and Linux

The install command copies the full SDK to `~/.local/share/moilang` and
places both launchers in `~/.local/bin`. Opening the app runs the bundled
SDK in its own terminal. To update the commands used by other terminals,
run the install command from the new image. It works offline.

The installer recognizes an existing SDK by its manifest, library and two
unchanged launchers. It tests the new SDK before switching both commands
and prints the location of the previous SDK backup. Repeating the same
version checks the installation. Older versions, custom launchers and
unrecognized installations are refused. Review any conflicting files
before moving them. User projects and the separate package cache stay in place.

Eject the DMG or remove the AppImage after installation. Open a fresh
terminal and run `command -v moil`, `command -v mpkg` and `moil --version`.
If another installation comes first, put the export below in your shell profile.

```sh
export PATH="$HOME/.local/bin:$PATH"
moil --version
mpkg new hello
cd hello
mpkg check --locked --offline
mpkg run --locked --offline
```

To uninstall, remove only the two launchers installed here and the SDK
directory. Keep your projects and the separate library cache.

### Build and verify the macOS image

On macOS 14 or newer with Xcode command line tools and Python 3.11 or newer,
run `bash scripts/package-desktop.sh "$SDK" "$VERSION" dist` from this checkout.
Use the extracted, verified SDK for the host architecture. The build creates a
temporary environment for the hash-pinned disk image tools. To build offline,
set `PIP_NO_INDEX=1` and point `PIP_FIND_LINKS` at the corresponding wheels.

The app and volume use the [Moi mark](https://github.com/moi-language/moidoks/blob/23af045cabb567bc19fbfd11680641cad1a6dbb4/mark.svg).
The build checks Finder metadata and both command entry points after mounting
the compressed image read-only. Check label contrast and alignment in Finder
when changing icon sizes or the standard and Retina backgrounds.
