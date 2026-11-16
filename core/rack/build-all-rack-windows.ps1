param(
    [switch]$Clean,
    [switch]$Package,
    [switch]$Install
)

$ErrorActionPreference = 'Stop'
$rackRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
# Every app whose manifest lists the rack target (core\scripts\Apps.ps1: stable ones, incubating
# ones too with $env:WOC_INCUBATING = '1'; an app whose requirements are missing, e.g. Goldenpond
# without its checkout, is skipped with a warning).
. (Join-Path $rackRoot '..\scripts\Apps.ps1')
$modules = Get-WocApps -Target rack

foreach ($module in $modules) {
    Write-Host "=== $module ==="
    & (Join-Path $rackRoot 'build-rack-windows.ps1') -Module $module -Clean:$Clean -Package:$Package -Install:$Install
    if ($LASTEXITCODE -ne 0) {
        throw "Rack build failed for $module"
    }
}
