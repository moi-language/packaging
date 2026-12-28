param([Parameter(Mandatory)][string]$Version, [Parameter(Mandatory)][string]$OutDir)
$ErrorActionPreference = 'Stop'
if ($Version -cnotmatch '^\d+\.\d+\.\d+(-preview\.\d+)?$') { throw 'Invalid version' }
foreach ($arch in 'x64','arm64') {
    $name = "Moilang-$Version-windows-$arch.msi"
    $sha = (Get-FileHash -LiteralPath (Join-Path $OutDir $name) -Algorithm SHA256).Hash
    $installer = @"
  - Architecture: $arch
    InstallerUrl: https://github.com/moi-language/packaging/releases/download/v$Version/$name
    InstallerSha256: $sha
"@
    @"
PackageIdentifier: Moislang.SDK
PackageVersion: $Version
PackageLocale: en-US
Publisher: Moilang
PackageName: Moilang SDK
License: Apache-2.0
ShortDescription: Moi compiler and package manager
PackageUrl: https://github.com/moi-language/packaging
InstallerType: wix
Scope: machine
UpgradeBehavior: install
Commands:
  - moil
  - mpkg
Installers:
$installer
ManifestType: singleton
ManifestVersion: 1.6.0
"@ | Set-Content -LiteralPath (Join-Path $OutDir "Moislang.SDK-$arch.yaml") -Encoding ascii
}
