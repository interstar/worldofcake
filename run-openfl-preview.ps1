[CmdletBinding()]
param(
    # An app with an OpenFL target (apps\<app>\manifest.edn).
    [Parameter(Mandatory = $true)]
    [string]$App,
    [switch]$BuildOnly,
    [ValidateSet('debug', 'release')]
    [string]$Configuration = 'debug'
)

$ErrorActionPreference = 'Stop'
$repoRoot = $PSScriptRoot
$env:WOC_NATIVE_INCLUDE = Join-Path $repoRoot 'core\native'
. (Join-Path $repoRoot 'core\scripts\Apps.ps1')
$manifest = Get-WocApp $App
if (-not ($manifest.targets.PSObject.Properties.Name -contains 'openfl')) { throw "$App has no OpenFL target (see its manifest.edn)" }
$projectFile = Join-Path $repoRoot "apps\$App\openfl\project.xml"

# Always build, then launch the exe by full path ourselves: `openfl test` launches it by
# bare name through cmd, which fails when NoDefaultCurrentDirectoryInExePath is set.
$arguments = @('run', 'openfl', 'build', $projectFile, 'windows')
if ($Configuration -eq 'debug') { $arguments += '-debug' }

Write-Host "build standalone OpenFL preview: $App"
& haxelib @arguments
if ($LASTEXITCODE -ne 0 -or $BuildOnly) { exit $LASTEXITCODE }

$exeName = ([xml](Get-Content -LiteralPath $projectFile)).project.app.file
$binDir = Join-Path $repoRoot "apps\$App\openfl\Export\windows\bin"
$exe = Join-Path $binDir "$exeName.exe"
Write-Host "run $exe"
& $exe
exit $LASTEXITCODE
