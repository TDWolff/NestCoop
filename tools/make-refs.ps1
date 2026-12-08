<#
.SYNOPSIS
  Builds the private reference pack CI needs to compile NestCoop: dist/nestcoop-refs.zip.

.DESCRIPTION
  NestCoop compiles against MelonLoader's DLLs and the Il2Cpp proxy assemblies MelonLoader generates from the game.
  The proxies are made from the game's code, so they must NOT go in this public repo or a public release. CI
  (.github/workflows/build.yml) downloads this pack from a PRIVATE GitHub repo instead.

  The script reads every <HintPath> from NestCoop/NestCoop.csproj, so the pack always holds exactly what the project
  references, laid out like an r2modman profile:
      MelonLoader/net6/*.dll                 (MelonLoader, Harmony, Il2CppInterop)
      MelonLoader/Il2CppAssemblies/*.dll     (game proxies)
  It prints the zip's SHA-256: put that in the repo variable REFS_SHA256, so CI refuses a changed pack.

  Rebuild the pack whenever the game updates or a reference is added to the csproj.

.PARAMETER ProfilePath
  The r2modman profile to copy from. Default: the same default as the csproj (profile "Default").

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools/make-refs.ps1
  powershell -ExecutionPolicy Bypass -File tools/make-refs.ps1 -ProfilePath "$env:APPDATA\r2modmanPlus-local\IronNestHeavyTurretSimulator\profiles\MainProfile"
#>
param(
    [string]$ProfilePath = "$env:APPDATA\r2modmanPlus-local\IronNestHeavyTurretSimulator\profiles\Default"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$csproj = Join-Path $root 'NestCoop\NestCoop.csproj'
$ml = Join-Path $ProfilePath 'MelonLoader'
if (-not (Test-Path (Join-Path $ml 'net6\MelonLoader.dll'))) { throw "MelonLoader not found under '$ProfilePath'." }

$out = Join-Path $root 'dist\refs'
$zip = Join-Path $root 'dist\nestcoop-refs.zip'
if (Test-Path $out) { Remove-Item $out -Recurse -Force }

$text = Get-Content -Raw -Encoding UTF8 $csproj
$hints = [regex]::Matches($text, '<HintPath>\$\((MLPath|Il2CppAsm)\)\\([^<]+)</HintPath>')
if ($hints.Count -eq 0) { throw "No HintPaths found in $csproj." }

$n = 0
foreach ($h in $hints) {
    $kind = $h.Groups[1].Value
    $rel = $h.Groups[2].Value
    if ($kind -eq 'MLPath') { $src = Join-Path $ml $rel; $dst = Join-Path $out "MelonLoader\$rel" }
    else { $src = Join-Path $ml "Il2CppAssemblies\$rel"; $dst = Join-Path $out "MelonLoader\Il2CppAssemblies\$rel" }
    if (-not (Test-Path $src)) { throw "Missing reference: $src (launch the game modded once with this profile)." }
    New-Item -ItemType Directory -Force (Split-Path -Parent $dst) | Out-Null
    Copy-Item $src $dst
    $n++
}

if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $out '*') -DestinationPath $zip
Remove-Item $out -Recurse -Force

$hash = (Get-FileHash $zip -Algorithm SHA256).Hash
Write-Host "Reference pack: $zip ($n assemblies)"
Write-Host "SHA-256: $hash"
Write-Host 'Keep this file private: it contains assemblies generated from the game.'
