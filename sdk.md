# Moi SDK

Extract the complete archive into an empty directory. Keep the `moi` tree
together. Add its `bin` directory to PATH. The following examples start in
the parent of the extracted `moi` directory and only change this session.

## Windows PowerShell

```powershell
$env:Path = (Resolve-Path .\moi\bin).Path + ";" + $env:Path
moil --version
mpkg new hello
Set-Location hello
mpkg check --locked --offline
mpkg run
```

The Windows launcher uses .NET Framework 4.x and Windows PowerShell.
The driver requests RemoteSigned only in its child process. Local policies
and download marks may prevent unsigned scripts from running. Check the
archive digest against the trusted release before using the SDK.

## Linux and macOS

```sh
export PATH="$PWD/moi/bin:$PATH"
moil --version
mpkg new hello
cd hello
mpkg check --locked --offline
mpkg run
```

The POSIX launchers use Bash to start the commands validated by the Moi
driver. Run `mpkg metadata --format-version 1` to see
the project and `mpkg build --release` to compile it.

## Contents and limits

`VERSION` names the SDK. `manifest.yaml` lists the components, source
revisions and per-file SHA-256 digests. The standard library is bundled.
Keep user projects and caches outside the SDK. The VM launchers use curl for public
HTTPS downloads. The launchers set `MPKG_PROXY` and `MOIL_REGISTRY` to
`https://mpkg.aggitech.com` and use its `/v1` API.
Run `mpkg add name` to save a requirement in `mpkg.yaml` and
`mpkg fetch --locked` to restore the pinned sources. VM publication supports
one local writer. Remote publication requires the native client. See `doc/mpkg/README.md`,
`supported-subset.md` and `known-limitations.md` for details.

With a MON-enabled compiler, keep a library's `.mon` and `.mlbc` files
together and run `mpkg install Answer.mon` inside the project. The client
checks the image digest, stores the dictionary in `libs/` and caches the
image in `~/.moilang/mlbc/`. Run `mpkg run --locked --offline` after restoring
any other dependencies. Only one installation can update a project at a time.

To upgrade, extract a new SDK separately and change PATH to its bin
directory. Remove that PATH entry to uninstall, then remove that SDK tree.

## Apple Silicon native bindings

SDKs with the native installer include the bundled `moi-foreign` generator.
Use trusted sources only. From a project with `moislang.properties` and
an existing source directory, run `mpkg install --native c MathApi math.c`.
The other language names are `cpp` and `rust`. Installation prints the Moi
import and object path. Use Xcode command line tools and, for Rust, an
installed Rust compiler. This preview supports a checked subset of source
declarations. Follow the generated import and link the reported objects.

```sh
moil build src/Main.moi -O3 --foreign-abi --emit-asm aarch64-apple-darwin -o app.s
clang++ app.s MathApi_ffi.c.o -o app
```
