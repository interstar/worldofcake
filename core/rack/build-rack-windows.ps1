param(
    # An app with a rack target (apps\<app>\manifest.edn).
    [Parameter(Mandatory = $true)]
    [string]$Module,
    [switch]$Clean,
    [switch]$Package,
    [switch]$Install
)

$ErrorActionPreference = 'Stop'
$rackRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent (Split-Path -Parent $rackRoot)
$moduleRoot = Join-Path $repoRoot "apps\$Module\rack"
. (Join-Path $rackRoot '..\scripts\Apps.ps1')
if (-not ((Get-WocApp $Module).targets.PSObject.Properties.Name -contains 'rack')) { throw "$Module has no rack target (see its manifest.edn)" }
# MSYS2 MinGW64 supplies make and g++; set MSYS2_ROOT if it is not installed at C:\msys64.
$msysRoot = if ($env:MSYS2_ROOT) { $env:MSYS2_ROOT } else { 'C:\msys64' }
$msysShell = Join-Path $msysRoot 'msys2_shell.cmd'
$cygpath = Join-Path $msysRoot 'usr\bin\cygpath.exe'

if (!(Test-Path -LiteralPath $msysShell)) { throw "MSYS2 is missing: $msysShell (set MSYS2_ROOT)" }
if (!(Test-Path -LiteralPath $moduleRoot)) { throw "Unknown module directory: $moduleRoot" }
$haxeExe = (Get-Command haxe -ErrorAction SilentlyContinue).Source
if (!$haxeExe) { throw 'haxe is not on PATH' }
$haxeRoot = Split-Path -Parent $haxeExe
$hxcppRoot = (haxelib libpath hxcpp).Trim()
if (!$hxcppRoot) { throw 'haxelib could not resolve hxcpp' }

# The Rack SDK matching the installed Rack host, fetched once into cache\ (gitignored).
$sdkVersion = '2.6.4'
$sdkSha256 = 'aa57b3d225c11b213faa2f0ce405971876473588ca4eb7de65e41e996e715aad'
$sdkDir = Join-Path $repoRoot "cache\Rack-SDK-$sdkVersion-win-x64"
$sdkRoot = Join-Path $sdkDir 'Rack-SDK'
if (!(Test-Path -LiteralPath $sdkRoot)) {
    $sdkZip = "$sdkDir.zip"
    if (!(Test-Path -LiteralPath $sdkZip)) {
        Write-Host "Downloading Rack SDK $sdkVersion"
        Invoke-WebRequest -Uri "https://vcvrack.com/downloads/Rack-SDK-$sdkVersion-win-x64.zip" -OutFile $sdkZip -UseBasicParsing
    }
    if ((Get-FileHash -LiteralPath $sdkZip -Algorithm SHA256).Hash.ToLower() -ne $sdkSha256) {
        Remove-Item -LiteralPath $sdkZip
        throw "Rack SDK download failed its checksum: $sdkZip"
    }
    Expand-Archive -LiteralPath $sdkZip -DestinationPath $sdkDir
    if (!(Test-Path -LiteralPath $sdkRoot)) { throw "Rack SDK archive did not contain Rack-SDK\: $sdkZip" }
}

$oldPath = $env:PATH
$oldMingwRoot = $env:MINGW_ROOT
try {
    $env:PATH = "$msysRoot\mingw64\bin;$msysRoot\usr\bin;$haxeRoot;$oldPath"
    $env:MINGW_ROOT = "$msysRoot\mingw64"

    $moduleMsys = (& $cygpath -u $moduleRoot).Trim()
    $sdkMsys = (& $cygpath -u $sdkRoot).Trim()
    $rackUserRoot = Join-Path $env:LOCALAPPDATA 'Rack2'
    $rackUserMsys = (& $cygpath -u $rackUserRoot).Trim()
    $artifactRoot = Join-Path $repoRoot "build\vcvrack\$Module\windows"
    $msysTempRoot = Join-Path $artifactRoot 'msys-tmp'
    New-Item -ItemType Directory -Path $msysTempRoot -Force | Out-Null
    $msysTemp = (& $cygpath -u $msysTempRoot).Trim()
    # Force the MinGW runtime path inside MSYS2 as well as in the parent
    # PowerShell process. g++ launches cc1plus.exe from libexec, so Windows
    # must resolve libisl/libgmp/libmpfr from mingw64/bin.
    $shellPrefix = "export PATH='/mingw64/bin:/usr/bin:`$PATH' TMP='$msysTemp' TEMP='$msysTemp' HOME='$msysTemp';"
    $hxcppMake = $hxcppRoot.Replace('\', '/')
    # Haxe/hxcpp runs below, from PowerShell, so make skips its codegen step.
    $makeOptions = "RACK_DIR='$sdkMsys' RACK_USER_DIR='$rackUserMsys' HXCPP='$hxcppMake' WOC_SKIP_CODEGEN=1"
    if ($Clean) {
        $cleanCommand = "$shellPrefix cd '$moduleMsys' && make $makeOptions clean"
        & $msysShell -defterm -no-start -mingw64 -c $cleanCommand
        if ($LASTEXITCODE -ne 0) { throw "Rack clean failed for $Module" }
        New-Item -ItemType Directory -Path $msysTempRoot -Force | Out-Null
    }

    # Run the Windows Haxe/hxcpp toolchain directly from PowerShell. Invoking
    # the Windows haxelib executable inside MSYS2 loses its configured library
    # repository when that shell has to fall back to a temporary HOME.
    $nativeRoot = Join-Path $artifactRoot 'native'
    # The module's hxcpp build is generated from its metadata (generate.ps1), with paths
    # relative to the repository root.
    $hxml = "generated/rack/haxe/$Module.hxml"
    if (!(Test-Path -LiteralPath (Join-Path $repoRoot $hxml))) { throw "Missing ${hxml}: run generate.ps1 first" }
    Push-Location $repoRoot
    try {
        # HXCPP_NO_CPP11: see common/platform-windows.mk (stock hxcpp 4.3.2 with GCC 16).
        & $haxeExe $hxml -cpp $nativeRoot -D HXCPP_MINGW -D HXCPP_NO_CPP11
        if ($LASTEXITCODE -ne 0) { throw "Haxe/hxcpp generation failed for $Module" }
    }
    finally {
        Pop-Location
    }
    $hxcppObjectRoot = Join-Path $nativeRoot 'obj\mingw64'
    $hxcppMain = Get-ChildItem -LiteralPath $hxcppObjectRoot -Filter '*___main__.o' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$hxcppMain) {
        throw "Haxe/hxcpp did not produce the expected Windows main object under: $hxcppObjectRoot"
    }
    $targets = @('build')
    if ($Install) {
        $targets = @('install')
    }
    elseif ($Package) {
        $targets = @('dist')
    }
    $targetText = $targets -join ' '
    $command = "$shellPrefix cd '$moduleMsys' && make $makeOptions $targetText"
    & $msysShell -defterm -no-start -mingw64 -c $command
    if ($LASTEXITCODE -ne 0) { throw "Rack make failed for $Module" }
}
finally {
    $env:PATH = $oldPath
    $env:MINGW_ROOT = $oldMingwRoot
}
