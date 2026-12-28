[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Archive,
    [Parameter(Mandatory)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$Sha256,
    [string]$Prefix = (Join-Path $HOME '.local\moi')
)
$ErrorActionPreference = 'Stop'
if (![IO.Path]::IsPathRooted($Prefix) -or (Test-Path -LiteralPath $Prefix)) {
    throw 'Choose a new absolute SDK directory'
}
$stage = Join-Path (Split-Path -Parent $Prefix) ('.sdk-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($stage) | Out-Null
try {
    $zip = Join-Path $stage 'sdk.zip'
    Copy-Item -LiteralPath $Archive -Destination $zip
    if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne $Sha256) { throw 'SDK SHA-256 mismatch' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $content = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach ($item in $content.Entries) {
            if ($item.FullName -cnotmatch '^moi/' -or $item.FullName -match '[:\\]|(^|/)\.\.(/|$)') {
                throw 'Unexpected SDK archive path'
            }
        }
    } finally { $content.Dispose() }
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $stage)
    $sdk = Join-Path $stage 'moi'
    $version = (Get-Content -LiteralPath (Join-Path $sdk 'VERSION') -Raw).Trim()
    if ($version -cnotmatch '^moi([0-9][A-Za-z0-9.-]*)$') { throw 'Invalid SDK version' }
    $payload = 'bin/moil-dist/' + $Matches[1]
    $properties = "$payload/library/moilang.properties"
    if (!(Test-Path -LiteralPath (Join-Path $sdk $properties))) { $properties = "$payload/library/moislang.properties" }
    foreach ($file in "$payload/manifest.yaml","$payload/moil-core.exe",$properties,
                      'manifest.yaml','bin/moil.ps1','bin/moil.exe','bin/mpkg.cmd','libexec/mpkg/mpkg.ps1','libexec/mpkg/mpkg.mlbc') {
        if (!(Get-Item -LiteralPath (Join-Path $sdk $file)).Length) { throw "Missing SDK file $file" }
    }
    [IO.Directory]::Move($sdk, $Prefix)
    Write-Host "Installed SDK. Add $Prefix\bin to PATH."
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force
}
