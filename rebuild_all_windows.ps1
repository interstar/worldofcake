[CmdletBinding()]
param(
    [ValidateSet('Release', 'Debug')]
    [string]$Config = 'Release',
    # Also install the Rack plugins into the local Rack user folder (%LOCALAPPDATA%\Rack2).
    [switch]$InstallRack,
    # A JUCE source checkout; by default core\juce\build-windows.ps1 fetches its pinned JUCE.
    [string]$JuceDir = $env:WOC_JUCE_DIR
)

# Clean, regenerate, test, build and package every World of Cake output on Windows, starting from a
# fresh clone: generated code, C++ and Haxe tests, OpenFL desktop apps, web previews, VCV Rack
# modules and JUCE VST3/standalone plugins. The Windows counterpart of rebuild_all_linux.sh.
#
# Installed once beforehand (see docs/BUILD_INSTRUCTIONS.md, "Build everything"):
#   Java 11+, Haxe 4.3.x (with haxelib), Git, Python 3, Visual Studio 2022 with the C++ workload,
#   and MSYS2 with: pacman -S --needed make zstd jq mingw-w64-x86_64-gcc
# Fetched by the scripts when missing: hxcpp/lime/openfl haxelibs, the Rack SDK, JUCE.
#
# Not covered: anything that needs a development checkout outside this repository. Layla is not
# needed (the generator is the vendored JAR); Goldenpond, which needs its own library checkout, is
# skipped (WOC_GOLDENPOND=off).

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
Set-Location $root
$env:WOC_GOLDENPOND = 'off'
# The apps come from their manifests (core\scripts\Apps.ps1): stable ones;
# $env:WOC_INCUBATING = '1' adds the incubating ones.
. (Join-Path $root 'core\scripts\Apps.ps1')
$msysRoot = if ($env:MSYS2_ROOT) { $env:MSYS2_ROOT } else { 'C:\msys64' }

function Step([string]$name) { Write-Host "`n=== $name ===" }

function Invoke-Native([string]$what, [scriptblock]$command) {
    & $command
    if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" }
}

Step 'Check prerequisites'
$missing = @()
foreach ($tool in 'java', 'haxe', 'haxelib', 'git') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { $missing += "$tool (not on PATH)" }
}
$python = if (Get-Command py -ErrorAction SilentlyContinue) { @('py', '-3') }
          elseif (Get-Command python -ErrorAction SilentlyContinue) { @('python') }
if (-not $python) { $missing += 'Python 3 (py or python on PATH)' }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vsRoot = if (Test-Path -LiteralPath $vswhere) {
    & $vswhere -latest -version '[17.0,18.0)' -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
}
if (-not $vsRoot) { $missing += 'Visual Studio 2022 with the C++ (x64) tools' }
foreach ($msysTool in 'msys2_shell.cmd', 'usr\bin\make.exe', 'mingw64\bin\g++.exe') {
    if (-not (Test-Path -LiteralPath (Join-Path $msysRoot $msysTool))) { $missing += "MSYS2 $msysTool under $msysRoot" }
}
# The Rack build puts both mingw64\bin and usr\bin on PATH, so either package provides these.
foreach ($msysTool in 'zstd.exe', 'jq.exe') {
    if (-not ((Test-Path -LiteralPath (Join-Path $msysRoot "usr\bin\$msysTool")) -or
              (Test-Path -LiteralPath (Join-Path $msysRoot "mingw64\bin\$msysTool")))) {
        $missing += "MSYS2 $msysTool under $msysRoot\usr\bin or $msysRoot\mingw64\bin"
    }
}
if ($missing) {
    throw ("Missing prerequisites:`n  " + ($missing -join "`n  ") +
           "`nMSYS2 packages: pacman -S --needed make zstd jq mingw-w64-x86_64-gcc (set MSYS2_ROOT if not C:\msys64).")
}

Step 'Haxe libraries'
# Pinned to the verified toolchain; installed if absent (a fresh install becomes the current version).
foreach ($lib in @(@('hxcpp', '4.3.2'), @('lime', '8.1.3'), @('openfl', '9.3.4'))) {
    $name, $version = $lib
    $listing = (& haxelib list $name 2>$null) -join ' '
    if ($listing -notmatch [regex]::Escape($version)) {
        Invoke-Native "haxelib install $name $version" { haxelib install $name $version --always }
        $listing = (& haxelib list $name 2>$null) -join ' '
    }
    if ($listing -notmatch "\[$([regex]::Escape($version))\]") {
        Write-Warning "$name $version is installed but not current ($listing); run: haxelib set $name $version"
    }
}

Step 'Clean generated and build outputs'
foreach ($dir in 'build', 'generated', 'website\site') {
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
}
Get-ChildItem -LiteralPath (Join-Path $root 'apps') -Directory | ForEach-Object {
    $export = Join-Path $_.FullName 'openfl\Export'
    if (Test-Path -LiteralPath $export) { Remove-Item -LiteralPath $export -Recurse -Force }
}

Step 'Generate every app for every target'
& "$root\generate.ps1"

Step 'Verify generated outputs and Rack sources'
& "$root\generate.ps1" -Check

Step 'Run native C++ unit tests'
$testOut = Join-Path $root 'build\tests'
New-Item -ItemType Directory -Force -Path $testOut | Out-Null
$oldPath = $env:PATH
try {
    $env:PATH = "$msysRoot\mingw64\bin;$oldPath"
    # Core's, then each app's (apps\<app>\test\native\*_test.cpp; generated code needs no requirement).
    $nativeTests = @(Get-ChildItem -LiteralPath (Join-Path $root 'core\test\native') -Filter '*_test.cpp')
    foreach ($app in Get-WocApps -IgnoreRequirements) {
        $dir = Join-Path $root "apps\$app\test\native"
        if (Test-Path -LiteralPath $dir) { $nativeTests += @(Get-ChildItem -LiteralPath $dir -Filter '*_test.cpp') }
    }
    foreach ($test in $nativeTests) {
        Write-Host "--- $($test.BaseName) ---"
        $exe = Join-Path $testOut "$($test.BaseName).exe"
        $appNative = Join-Path $test.DirectoryName '..\..\native'
        Invoke-Native "Compiling $($test.Name)" { g++ -std=c++17 -I core/native -I generated/rack/native -I $appNative $test.FullName -o $exe }
        Invoke-Native $test.BaseName { & $exe }
    }
}
finally {
    $env:PATH = $oldPath
}

Step 'Run Haxe headless tests (interpreter and native)'
& "$root\build-headless.ps1" -Target all

Step 'Build OpenFL desktop apps'
foreach ($app in Get-WocApps -Target openfl) {
    Write-Host "--- $app ---"
    Invoke-Native "OpenFL build of $app" { & "$root\run-openfl-preview.ps1" -App $app -BuildOnly -Configuration release }
}

Step 'Build web previews'
$pythonExe, $pythonArgs = $python
Invoke-Native 'Web preview build' { & $pythonExe @pythonArgs "$root\website\make.py" }

Step 'Build and package Rack modules'
& "$root\core\rack\build-all-rack-windows.ps1" -Clean -Package -Install:$InstallRack

Step 'Build JUCE plugins (VST3 and standalone)'
foreach ($app in Get-WocApps -Target juce) {
    Write-Host "--- $app ---"
    $juceArgs = @{ App = $app; Config = $Config }
    if ($JuceDir) { $juceArgs.JuceDir = $JuceDir }
    & "$root\core\juce\build-windows.ps1" @juceArgs
}

Step 'Complete'
Write-Host "OpenFL apps:    apps\<app>\openfl\Export\windows\bin"
Write-Host "Web previews:   website\site"
Write-Host "Rack plugins:   build\vcvrack\<module>\windows\dist"
Write-Host "JUCE plugins:   build\juce\cmake-vs2022\WorldOfCake<Plugin>_artefacts\$Config"
