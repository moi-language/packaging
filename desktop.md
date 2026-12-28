# Moilang SDK downloads

Each installer includes both `moil` and `mpkg`. Choose one download for your machine.
Compare the SHA-256 with `SHA256SUMS` before opening it. The preview packages
are unsigned and the macOS application is not notarized.

## GitHub sign-in

Run `mpkg login` and enter the displayed code at https://github.com/login/device.
Use `mpkg whoami` to verify your account in another terminal. The official registry
session lasts up to 24 hours. Run `mpkg logout` to revoke it. Package search
works without signing in. Windows uses owner-only NTFS permissions.

## Windows

Open the x64 or arm64 MSI, then start a new terminal. The installer adds
`C:\Program Files\Moislang\SDK\bin` to the machine PATH. If a previous compiler
is first on PATH, check `where.exe moil`.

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

## Linux x86_64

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

The app and volume use the [Moi mark](https://github.com/moislang/moidoks/blob/23af045cabb567bc19fbfd11680641cad1a6dbb4/mark.svg).
The build checks Finder metadata and both command entry points after mounting
the compressed image read-only. Check label contrast and alignment in Finder
when changing icon sizes or the standard and Retina backgrounds.

### Apple Silicon native SDK staging

The ARM64 desktop build can combine a new native compiler with the verified
preview.14 VM client. This path also builds the Moi foreign generator and
the native installer. Their source revisions come from the selected Moil
and mpkg commits. The bytecode client stays pinned by revision and SHA-256.
Set `MOIL_REVISION` for the staging step to pin a later generator
revision. Staging refuses a change anywhere in the bootstrap source tree.
The versioned compiler must reproduce its own assembly.
The desktop installer upgrades both standard launchers as before.

Set `MOIL_REPO` and `MPKG_REPO` to checkouts of the selected revisions of
`moislang/moil` and `moislang/mpkg`, and `MOIL_SEED` to the matching absolute
native compiler executable. Set `BASE_SDK` to the extracted
`Moilang.app/Contents/Resources/moi` from the verified Apple Silicon
preview.14 DMG. Verify the [published release](https://github.com/moislang/packaging/releases/tag/v0.1.0-preview.14)
before executing that compiler. The expected DMG SHA-256 is
`bbd35e715fdb2bed03b05681ff966214fb6fb3dd21e8db89da41d892a526b3f0`.
Use a fresh SDK output directory. The examples require Xcode command line
tools, Python 3, Rust and a compatible compiler seed.

```sh
export MOIL_BUILD_VERSION=0.1.0-preview.15
bash scripts/build-desktop-compiler.sh build/release
bash scripts/stage-desktop-arm64.sh "$BASE_SDK" build/release build/moi
bash scripts/test-desktop-foreign.sh "$BASE_SDK" build/moi
bash scripts/package-desktop.sh build/moi "$MOIL_BUILD_VERSION" dist
```

Run the upgrade test with a local Rust toolchain installed. It uses a
temporary home, runs an existing project offline, installs six local
native source modules, links them into one executable and checks each
result. The downloaded desktop image remains unsigned and unnotarized.
