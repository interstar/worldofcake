[CmdletBinding()]
param(
    [ValidateSet("all", "interp", "native")]
    [string] $Target = "all"
)

# Runs every Haxe headless test under core/test and apps/<app>/test: the --interp suites in the interpreter, and the
# -cpp suites compiled with hxcpp (MSVC) and then run. Generate first (they use generated/openfl).

$ErrorActionPreference = "Stop"
$repoRoot = $PSScriptRoot
$suites = @()
$suites += Get-ChildItem -LiteralPath (Join-Path $repoRoot "core\test") -Filter "*.hxml"
Get-ChildItem -LiteralPath (Join-Path $repoRoot "apps") -Directory | ForEach-Object {
    $t = Join-Path $_.FullName 'test'
    if (Test-Path -LiteralPath $t) { $suites += Get-ChildItem -LiteralPath $t -Filter "*.hxml" }
}
$suites = $suites | Sort-Object Name

function Get-HxmlValue([string]$hxmlPath, [string]$flag) {
    foreach ($line in Get-Content -LiteralPath $hxmlPath) {
        if ($line -match "^\s*$([regex]::Escape($flag))\s+(\S+)") { return $Matches[1] }
    }
    return $null
}

function Invoke-HaxeInterpreterTests {
    Push-Location $repoRoot
    try {
        foreach ($suite in $suites | Where-Object { Select-String -LiteralPath $_.FullName -Pattern '^\s*--interp' -Quiet }) {
            Write-Host "--- $($suite.Name) ---"
            & haxe $suite.FullName
            if ($LASTEXITCODE -ne 0) { throw "$($suite.Name) failed with exit code $LASTEXITCODE" }
        }

        $goldenpondRoot = if ($env:GOLDENPOND_ROOT) { $env:GOLDENPOND_ROOT } else { Join-Path (Split-Path $repoRoot -Parent) 'goldenpond\goldenpond' }
        $goldenpondSource = Join-Path $goldenpondRoot 'current\haxe\src\goldenpond'
        # Goldenpond needs its own (external) library checkout; WOC_GOLDENPOND=off skips it.
        if ($env:WOC_GOLDENPOND -ne 'off' -and (Test-Path -LiteralPath $goldenpondSource)) {
            & haxe --interp -cp (Join-Path $repoRoot 'core\haxe') -cp (Join-Path $repoRoot 'apps\goldenpond\haxe') -cp (Join-Path $repoRoot 'apps\goldenpond\test\haxe') -cp (Join-Path $repoRoot 'generated\openfl\haxe') -cp $goldenpondSource --main test.TestGoldenpondScoreCompiler
            if ($LASTEXITCODE -ne 0) { throw "Goldenpond compiler test failed with exit code $LASTEXITCODE" }
        } else {
            Write-Warning "Skipping the Goldenpond compiler test (no checkout at $goldenpondSource, or WOC_GOLDENPOND=off)."
        }
    }
    finally {
        Pop-Location
    }
}

function Invoke-HxcppNativeTests {
    # Visual Studio 2022 (any edition) with the C++ workload.
    $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path -LiteralPath $vswhere)) { throw "Visual Studio 2022 is not installed (no vswhere.exe)" }
    $vsRoot = & $vswhere -latest -version "[17.0,18.0)" -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    $vcvars = if ($vsRoot) { Join-Path $vsRoot "VC\Auxiliary\Build\vcvars64.bat" }
    if (-not $vcvars -or -not (Test-Path -LiteralPath $vcvars)) {
        throw "Visual Studio 2022 with the C++ (x64) tools is not installed"
    }

    Push-Location $repoRoot
    try {
        foreach ($suite in $suites | Where-Object { Get-HxmlValue $_.FullName '-cpp' }) {
            Write-Host "--- $($suite.Name) ---"
            # NO_AUTO_MSVC: hxcpp's own Visual Studio detection loses the compiler environment here.
            & cmd.exe /d /c "call `"$vcvars`" && haxe $($suite.FullName) -D NO_AUTO_MSVC -D HXCPP_M64"
            if ($LASTEXITCODE -ne 0) { throw "$($suite.Name) failed to build (exit code $LASTEXITCODE)" }

            # hxcpp names the executable after the main class.
            $main = (Get-HxmlValue $suite.FullName '-main').Split('.')[-1]
            $exe = Join-Path $repoRoot ((Get-HxmlValue $suite.FullName '-cpp') + "\$main.exe")
            if (-not (Test-Path -LiteralPath $exe)) { throw "$($suite.Name) produced no executable: $exe" }
            & $exe
            if ($LASTEXITCODE -ne 0) { throw "$($suite.Name) failed with exit code $LASTEXITCODE" }
        }
    }
    finally {
        Pop-Location
    }
}

if ($Target -in @("all", "interp")) {
    Invoke-HaxeInterpreterTests
}
if ($Target -in @("all", "native")) {
    Invoke-HxcppNativeTests
}
