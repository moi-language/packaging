param(
    [Parameter(Mandatory)][string]$Sdk,
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$OutDir,
    [ValidateSet('x64','arm64')][string]$Architecture='x64',
    [switch]$TestInstall
)
$ErrorActionPreference = 'Stop'
if ($Version -cnotmatch '^(\d+)\.(\d+)\.(\d+)(?:-preview\.(\d+))?$') { throw 'Invalid version' }
# MSI compares three numeric fields. Reserve slot 999 for each final patch.
$slot = if ($Matches[4]) { [uint32]$Matches[4] } else { 999 }
if ($Matches[4] -and $slot -ge 999) { throw 'Preview number must be below 999' }
$build = 1000 * [uint32]$Matches[3] + $slot
if ($build -gt 65535) { throw 'MSI build overflow' }
$msiVersion = "$($Matches[1]).$($Matches[2]).$build"
$Sdk = (Resolve-Path -LiteralPath $Sdk).Path
if ((Get-Content -LiteralPath "$Sdk/VERSION" -Raw).Trim() -cne "moi$Version") { throw 'Wrong SDK version' }
[IO.Directory]::CreateDirectory($OutDir) | Out-Null
$msi = Join-Path (Resolve-Path $OutDir) "Moilang-$Version-windows-$Architecture.msi"
& wix build "$PSScriptRoot/../windows/Moilang.wxs" -arch $Architecture -d "Version=$msiVersion" -d "SourceDir=$Sdk" -o $msi
if ($LASTEXITCODE) { throw 'WiX build failed' }
if ($TestInstall) {
    if ($env:GITHUB_ACTIONS -ne 'true') { throw 'Install tests require a clean CI runner' }
    $bin = Join-Path $env:ProgramFiles 'Moislang\SDK\bin'
    if (Test-Path $bin) { throw 'Already installed' }
    function Invoke-Msi([string]$action) {
        $process = Start-Process msiexec.exe -ArgumentList "$action `"$msi`" /quiet /norestart" -WindowStyle Hidden -Wait -PassThru
        if ($process.ExitCode -notin 0,3010) { throw "msiexec failed with $($process.ExitCode)" }
    }
    Invoke-Msi '/i'
    Write-Host "Installed SDK for $Architecture"
    try {
        if ((& "$bin\moil.exe" --version) -ne "moil $Version") { throw 'Compiler version mismatch' }
        & "$bin\mpkg.cmd" --help
        if ($LASTEXITCODE) { throw 'mpkg failed' }
        $project = Join-Path $env:RUNNER_TEMP "sdk-$Architecture"
        New-Item -ItemType Directory -Path $project -ErrorAction Stop | Out-Null
        Push-Location $project
        try {
            Write-Host "Creating sample project"
            & "$bin\mpkg.cmd" new sample
            if ($LASTEXITCODE) { throw 'mpkg new failed' }
            Set-Location sample
            @'
package sample
import moilang.library.core.Some
import moilang.library.core.Option
func main(): int {
    let value: Option<int> = Some(42)
    if value.valueOr(0) != 42 { return 1 }
    return 0
}
'@ | Set-Content -Encoding ascii Main.moi
            & "$bin\mpkg.cmd" check --locked --offline
            if ($LASTEXITCODE) { throw 'Bundled library check failed' }
            & "$bin\mpkg.cmd" run --locked --offline
            if ($LASTEXITCODE -ne 0) { throw "Bundled SDK execution failed with $LASTEXITCODE" }
            Write-Host "Bundled library and mpkg execution passed"
        } finally { Pop-Location }
    } finally { Invoke-Msi '/x' }
    if (Test-Path "$bin\moil.exe") { throw 'Uninstall failed' }
    Write-Host "Uninstalled SDK for $Architecture"
}
