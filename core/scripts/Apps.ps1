# Which apps a build includes, from the app manifests (apps/<app>/manifest.edn). Dot-sourced by the
# Windows build scripts, so that none of them names an app:
#
#   . (Join-Path $repoRoot 'core\scripts\Apps.ps1')
#   foreach ($app in Get-WocApps -Target rack) { ... }
#
# The PowerShell counterpart of core/scripts/apps.sh; see there for the rules (stable apps, plus
# incubating ones when $env:WOC_INCUBATING is 1, leaving out any whose requirements are missing).

$script:WocRoot = (Resolve-Path (Join-Path (Join-Path $PSScriptRoot '..') '..')).Path
$script:WocAppsDir = Join-Path (Join-Path $script:WocRoot 'generated') 'apps'
$script:WocAppsJson = Join-Path $script:WocAppsDir 'apps.json'

function Update-WocApps {
    $jar = if ($env:WOC_JAR) { $env:WOC_JAR } else { Join-Path (Join-Path (Join-Path $script:WocRoot 'vendor') 'layla') 'worldofcake-laylagen.jar' }
    $stale = -not (Test-Path -LiteralPath $script:WocAppsJson)
    if (-not $stale) {
        $written = (Get-Item -LiteralPath $script:WocAppsJson).LastWriteTimeUtc
        $newer = Get-ChildItem -Path (Join-Path (Join-Path (Join-Path $script:WocRoot 'apps') '*') 'manifest.edn') |
            Where-Object { $_.LastWriteTimeUtc -gt $written }
        $stale = [bool]$newer -or ((Get-Item -LiteralPath (Join-Path $script:WocRoot 'apps')).LastWriteTimeUtc -gt $written)
    }
    if ($stale) {
        & java -cp $jar clojure.main -m worldofcake.laylagen.apps --root $script:WocRoot | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'App manifests have problems (see above)' }
        # Unchanged output isn't rewritten; mark it current.
        Get-ChildItem -Path (Join-Path $script:WocAppsDir 'apps.*') | ForEach-Object { $_.LastWriteTimeUtc = [DateTime]::UtcNow }
    }
}

function Get-WocManifests {
    Update-WocApps
    (Get-Content -LiteralPath $script:WocAppsJson -Raw | ConvertFrom-Json).apps
}

function Get-WocGoldenpondRoot {
    if ($env:GOLDENPOND_ROOT) { $env:GOLDENPOND_ROOT } else { Join-Path (Join-Path (Split-Path $script:WocRoot -Parent) 'goldenpond') 'goldenpond' }
}

function Test-WocRequirement([string]$Requirement) {
    switch ($Requirement) {
        'goldenpond' {
            return ($env:WOC_GOLDENPOND -ne 'off') -and
                (Test-Path -LiteralPath (Join-Path (Get-WocGoldenpondRoot) (Join-Path 'current' (Join-Path 'haxe' (Join-Path 'src' 'goldenpond')))))
        }
        default { return $false }
    }
}

# Extra haxe arguments an app's requirements bring (their classpaths), for its builds and tests.
function Get-WocAppHaxeArgs([string]$Id) {
    $result = @()
    foreach ($req in (Get-WocApp $Id).requires) {
        switch ($req) {
            'goldenpond' { $result += @('-cp', (Join-Path (Get-WocGoldenpondRoot) (Join-Path 'current' (Join-Path 'haxe' (Join-Path 'src' 'goldenpond'))))) }
        }
    }
    $result
}

# The manifests of the apps this build includes for a target ('all': whatever their targets).
# -IgnoreRequirements includes apps whose requirements are missing (generating an app's code needs
# none of them; building it does).
function Get-WocAppManifests([string]$Target = 'all', [switch]$IgnoreRequirements) {
    foreach ($app in Get-WocManifests) {
        if ($Target -ne 'all' -and -not ($app.targets.PSObject.Properties.Name -contains $Target)) { continue }
        if ($app.status -eq 'incubating' -and $env:WOC_INCUBATING -ne '1') { continue }
        if ($IgnoreRequirements) { $app; continue }
        $missing = @($app.requires | Where-Object { -not (Test-WocRequirement $_) })
        if ($missing.Count -gt 0) {
            Write-Warning "Skipping $($app.id): needs $($missing -join ', ') (see core/scripts/apps.sh)"
            continue
        }
        $app
    }
}

# The ids of those apps.
function Get-WocApps([string]$Target = 'all', [switch]$IgnoreRequirements) {
    @(Get-WocAppManifests -Target $Target -IgnoreRequirements:$IgnoreRequirements | ForEach-Object { $_.id })
}

# One app's manifest, whatever its status; throws for an unknown app.
function Get-WocApp([string]$Id) {
    $app = Get-WocManifests | Where-Object { $_.id -eq $Id }
    if (-not $app) { throw "Unknown app '$Id' (no apps\$Id\manifest.edn)" }
    $app
}
