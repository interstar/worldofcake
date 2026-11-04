param(
    [ValidateSet("Release", "Debug")]
    [string]$Config = "Release",
    [ValidateSet("Gbloink", "TimeSliders", "Goldenpond", "KDiagram", "Zewp")]
    [string]$Plugin = "Gbloink",
    # A CMake target; defaults to the plugin's VST3 and standalone (WorldOfCake<Plugin>_All).
    [string]$Target,
    # A JUCE source checkout. Defaults to $env:WOC_JUCE_DIR, else JUCE $JuceVersion fetched into
    # derivatives\JUCE-<version> (gitignored).
    [string]$JuceDir = $env:WOC_JUCE_DIR
)

$ErrorActionPreference = "Stop"
$JuceVersion = "8.0.15"

# Some shells launch Codex with both `Path` and `PATH` entries. MSBuild treats
# those as duplicate keys when it constructs the compiler environment.
$CanonicalPath = $env:Path
Remove-Item Env:Path -ErrorAction SilentlyContinue
$env:Path = $CanonicalPath

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$BuildRoot = Join-Path $Root "build\juce"
$pluginDir = @{ Gbloink = "gbloink"; TimeSliders = "timeslider"; Goldenpond = "goldenpond"; KDiagram = "kdiagram"; Zewp = "zewp" }[$Plugin]
if (-not $Target) { $Target = "WorldOfCake${Plugin}_All" }
$HxcppOutput = Join-Path $BuildRoot ("{0}\hxcpp" -f $pluginDir)
$CMakeBuild = Join-Path $BuildRoot "cmake-vs2022"
# Each plugin's Haxe build is generated from its metadata (generate.ps1) against the JUCE
# tree, with paths relative to the repository root.
$hxml = "generated\juce\haxe\$pluginDir.hxml"
if (-not (Test-Path -LiteralPath (Join-Path $Root $hxml))) { throw "Missing ${hxml}: run generate.ps1 first" }

# Visual Studio 2022 (any edition) with the C++ workload, and the CMake it bundles.
$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path -LiteralPath $vswhere)) { throw "Visual Studio 2022 is not installed (no vswhere.exe)" }
$VsRoot = & $vswhere -latest -version "[17.0,18.0)" -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $VsRoot) { throw "Visual Studio 2022 with the C++ (x64) tools is not installed" }
$VsDev = Join-Path $VsRoot "Common7\Tools\VsDevCmd.bat"
$CMake = Join-Path $VsRoot "Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"

if (-not $JuceDir) {
    $JuceDir = Join-Path $Root "derivatives\JUCE-$JuceVersion"
    if (-not (Test-Path -LiteralPath (Join-Path $JuceDir "CMakeLists.txt"))) {
        Write-Host "Fetching JUCE $JuceVersion into $JuceDir"
        & git clone --depth 1 --branch $JuceVersion https://github.com/juce-framework/JUCE.git $JuceDir
        if ($LASTEXITCODE -ne 0) { throw "Could not fetch JUCE $JuceVersion" }
    }
}

foreach ($Path in @($CMake, $VsDev, (Join-Path $JuceDir "CMakeLists.txt"))) {
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Required build dependency not found: $Path"
    }
}

$HxcppLines = & haxelib path hxcpp
if ($LASTEXITCODE -ne 0 -or $HxcppLines.Count -eq 0) {
    throw "hxcpp is not available through haxelib"
}
$HxcppRoot = $HxcppLines[0].TrimEnd('/', '\')

New-Item -ItemType Directory -Force -Path $BuildRoot | Out-Null
$HxcppDebug = if ($Config -eq "Debug") { " -debug" } else { "" }
$HxcppCommand = "call `"$VsDev`" -arch=x64 -host_arch=x64 && haxe $hxml -cpp `"$HxcppOutput`" -D windows -D NO_AUTO_MSVC$HxcppDebug"
Push-Location $Root
try {
    & cmd.exe /d /c $HxcppCommand
    if ($LASTEXITCODE -ne 0) { throw "$Plugin hxcpp build failed" }
} finally {
    Pop-Location
}

$HxcppObjectPattern = if ($Config -eq "Debug") { "msvc*64-debug" } else { "msvc*64" }
$HxcppObjectDir = Get-ChildItem -LiteralPath (Join-Path $HxcppOutput "obj") -Directory |
    Where-Object { $_.Name -like $HxcppObjectPattern } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1
if ($null -eq $HxcppObjectDir) {
    throw "Could not locate the compiled hxcpp object directory"
}

# Point CMake at this plugin's hxcpp output for this configuration only; the other plugins keep
# whatever an earlier run cached.
$CMakeName = $pluginDir.ToUpperInvariant()
& $CMake -S $PSScriptRoot -B $CMakeBuild -G "Visual Studio 17 2022" -A x64 `
    "-DWOC_JUCE_DIR=$JuceDir" `
    "-DWOC_HXCPP_ROOT=$HxcppRoot" `
    "-DWOC_${CMakeName}_HXCPP_DIR=$HxcppOutput" `
    "-DWOC_${CMakeName}_HXCPP_OBJECT_DIR=$($HxcppObjectDir.FullName)"
if ($LASTEXITCODE -ne 0) { throw "CMake configure failed" }

& $CMake --build $CMakeBuild --config $Config --target $Target
if ($LASTEXITCODE -ne 0) { throw "CMake build failed" }

Write-Host "Artefacts: $CMakeBuild\WorldOfCake${Plugin}_artefacts\$Config"
