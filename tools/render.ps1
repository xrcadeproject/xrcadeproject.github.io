# Renders every picture of the website.
#   ./tools/render.ps1 -Godot <exe> -Version 0.3.0       a release with its cabinets, fetched from GitHub
#   ./tools/render.ps1 -Godot <exe> -Project <folder>    a checkout, built and imported, with its cabinets in mods/
# Needs a graphics card, a window, git, the .NET SDK and ffmpeg.
param(
    [Parameter(Mandatory)] [string] $Godot,
    [Parameter(Mandatory, ParameterSetName = 'Version')] [string] $Version,
    [Parameter(Mandatory, ParameterSetName = 'Project')] [string] $Project
)
$ErrorActionPreference = 'Stop'
$site = Split-Path $PSScriptRoot
$out = Join-Path $PSScriptRoot 'out'
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory "$out/settings" | Out-Null

function Get-Release([string] $repository, [string] $tag, [string] $folder) {
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "v$tag" "https://github.com/$repository" $folder
    if ($LASTEXITCODE) { throw "$repository v$tag cannot be cloned" }
}

$appData = $env:APPDATA
$env:APPDATA = "$out/settings"
try {
    if ($Version) {
        $Project = "$out/xrcade"
        Get-Release 'xrcadeproject/xrcade' $Version $Project
        foreach ($cabinet in Get-Content "$Project/tools/cabinets.json" -Raw | ConvertFrom-Json) {
            Get-Release $cabinet.repository $cabinet.version "$Project/mods/$($cabinet.id)"
        }
        $env:APPDATA = $appData
        dotnet build $Project --nologo -v quiet *> "$out/build.log"
        if ($LASTEXITCODE) { throw "The build failed, see $out/build.log" }
        $env:APPDATA = "$out/settings"
        & $Godot --headless --xr-mode off --path $Project --import *> "$out/import.log"
    }
    $Project = (Resolve-Path $Project).Path
    $common = '--path', $Project, '--xr-mode', 'off', '--script', "$PSScriptRoot/render.gd", '--', "--out=$out"
    & $Godot @common *> "$out/dark.log"
    & $Godot @common '--game-phase=ring:Playing,washer:Playing' *> "$out/lit.log"
} finally { $env:APPDATA = $appData }

$names = 'room-front', 'room-ring', 'pair' | ForEach-Object { $_; "$_-lit" }
foreach ($name in $names) {
    if (-not (Test-Path "$out/$name.png")) { throw "$name was not rendered, see $out/dark.log and $out/lit.log" }
}
foreach ($name in $names) {
    ffmpeg -nostdin -v error -y -i "$out/$name.png" -c:v libwebp -quality 86 "$site/img/$name.webp"
    if ($LASTEXITCODE) { throw "ffmpeg failed for $name" }
}
ffmpeg -nostdin -v error -y -i "$out/pair-lit.png" -vf 'crop=2400:1228:0:0,scale=1232:630,crop=1200:630' -q:v 3 "$site/img/social.jpg"

$from = [ordered]@{ xrcade = $Project; wacvr = "$Project/mods/ring"; maidxr = "$Project/mods/washer" }
$lines = foreach ($part in $from.Keys) { "$part $(git -C $from[$part] rev-parse HEAD) $(git -C $from[$part] describe --tags --always)" }
Set-Content "$site/img/rendered-from.txt" $lines
$lines
