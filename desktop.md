# Moilang SDK downloads

Each installer includes both `moil` and `mpkg`. Choose one download for your machine.
Compare the SHA-256 with `SHA256SUMS` before opening it. The preview packages
are unsigned and the macOS application is not notarized.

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

Open the DMG for Apple Silicon (arm64) or Intel (x86_64). Drag `Moilang.app`
to Applications. Open it to start Terminal with the two commands available.
For an existing shell, use
`export PATH="/Applications/Moilang.app/Contents/Resources/moi/bin:$PATH"`.

## Linux x86_64

Download the AppImage into an empty folder. Run the following commands there.

```sh
chmod +x Moilang-*.AppImage
./Moilang-*.AppImage moil --version
./Moilang-*.AppImage mpkg --help
```

On systems without FUSE, insert `--appimage-extract-and-run` immediately
after the AppImage filename. The current working directory is preserved.
