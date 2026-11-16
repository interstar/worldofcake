[CmdletBinding()]
param(
    # An app name, or 'all'.
    [string]$App = 'all',
    [ValidateSet('all', 'openfl', 'juce', 'rack', 'web')]
    [string]$Target = 'all',
    # Verify the generated files are current; write nothing.
    [switch]$Check,
    # The generator's Java classpath. Defaults to the bundled JAR.
    [string]$Classpath
)

# Generates every app's code for each of its targets. The apps and their targets come from the
# app manifests (apps\<app>\manifest.edn, see core\scripts\Apps.ps1): 'all' is every stable app
# (incubating ones too with $env:WOC_INCUBATING = '1'), including those whose requirements are
# missing, since generating needs none of them. An app named explicitly is generated whatever its
# status. See
# docs/APP_TARGETS.md and docs/BUILD_INSTRUCTIONS.md.

$ErrorActionPreference = 'Stop'
$repoRoot = $PSScriptRoot
$targets = if ($Target -eq 'all') { @('openfl', 'juce', 'rack', 'web') } else { @($Target) }

if (-not $Classpath) {
    $Classpath = Join-Path $repoRoot 'vendor\layla\worldofcake-laylagen.jar'
    if (-not (Test-Path -LiteralPath $Classpath)) { throw "Missing bundled generator JAR: $Classpath" }
}

# The app list (generated\apps\) is itself generated from the manifests; -Check verifies it too.
$env:WOC_JAR = $Classpath
. (Join-Path $repoRoot 'core\scripts\Apps.ps1')
if ($Check) {
    & java -cp $Classpath clojure.main -m worldofcake.laylagen.apps --root $repoRoot --check | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'generated\apps is stale: run generate.ps1' }
}
$apps = if ($App -eq 'all') { Get-WocApps -IgnoreRequirements } else { @((Get-WocApp $App).id) }

function Invoke-Generator([string]$Main, [string[]]$Arguments) {
    $all = @('-cp', $Classpath, 'clojure.main', '-m', $Main) + $Arguments
    if ($Check -and $Main -ne 'worldofcake.laylagen.rack-metadata-check') { $all += '--check' }
    & java @all
    if ($LASTEXITCODE -ne 0) { throw "Generator $Main failed for $($Arguments -join ' ')" }
}

foreach ($appName in $apps) {
    $appDir = Join-Path $repoRoot "apps\$appName"
    $appTargets = (Get-WocApp $appName).targets.PSObject.Properties.Name
    foreach ($targetName in $targets) {
        # Only the targets the app's manifest lists.
        if (-not ($appTargets -contains $targetName)) { continue }
        # Each target has its own tree; its builds see only that tree.
        $haxeOut = Join-Path $repoRoot "generated\$targetName\haxe"
        $native = Join-Path $repoRoot "generated\$targetName\native"
        if (-not $Check) {
            # Start this app's part of the tree afresh, so files a target no longer generates do not linger.
            foreach ($stale in @("$haxeOut\generated\$appName", "$native\worldofcake\generated\$appName",
                                 "$native\worldofcake\generated\juce\$appName", "$native\worldofcake\generated\rack\$appName")) {
                if (Test-Path -LiteralPath $stale) { Remove-Item -LiteralPath $stale -Recurse -Force }
            }
        }

        # The app's code: control IDs, metadata and model data, plus layout constants and composition
        # for targets this generator draws (Rack's rack.edn says :generate-views false). The target
        # also names the build: JUCE and Rack get generated\<target>\haxe\<app>.hxml.
        $coreFrom = @('--app', $appDir, '--target', $targetName)
        Invoke-Generator 'worldofcake.laylagen.main' ($coreFrom + @('--output', $haxeOut, '--native-output', $native))

        if ($targetName -eq 'rack') {
            $moduleDir = Join-Path $repoRoot "apps\$appName\rack"
            $from = @('--app', $appDir, '--target', 'rack')
            $layoutFrom = $from
            Invoke-Generator 'worldofcake.laylagen.rack-metadata-generate' ($from + @('--output', $native))
            Invoke-Generator 'worldofcake.laylagen.rack-layout-generate' ($layoutFrom + @('--output', $moduleDir, '--native-output', $native))
            if ($Check) {
                Invoke-Generator 'worldofcake.laylagen.rack-metadata-check' ($from + @('--module-dir', $moduleDir, '--generated-root', $native))
            }
        }
    }
}
exit 0
