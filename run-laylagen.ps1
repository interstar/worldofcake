[CmdletBinding()]
param(
    [ValidateSet('generate', 'check', 'test')]
    [string]$Task = 'generate',
    [string]$App = 'all',
    [ValidateSet('all', 'openfl', 'juce', 'rack', 'web')]
    [string]$Target = 'all',
    # A checkout of the layla source. Defaults to $env:LAYLA_ROOT, as for
    # laylagen/package-worldofcake-laylagen.sh.
    [string]$LaylaRoot = $env:LAYLA_ROOT
)

# Generator development: the same generation as generate.ps1, run from the generator's
# Clojure source rather than the bundled JAR, plus the generator's own tests.

$ErrorActionPreference = 'Stop'
$repoRoot = $PSScriptRoot
if (-not $LaylaRoot) { throw 'Set LAYLA_ROOT (or pass -LaylaRoot) to a checkout of the layla source' }

$mavenRoot = Join-Path $env:USERPROFILE '.m2\repository'
$classpathParts = @(
    (Join-Path $repoRoot 'laylagen\src'),
    (Join-Path $repoRoot 'laylagen\test'),
    (Join-Path $LaylaRoot 'src'),
    (Join-Path $mavenRoot 'org\clojure\clojure\1.11.1\clojure-1.11.1.jar'),
    (Join-Path $mavenRoot 'org\clojure\spec.alpha\0.3.218\spec.alpha-0.3.218.jar'),
    (Join-Path $mavenRoot 'org\clojure\core.specs.alpha\0.2.62\core.specs.alpha-0.2.62.jar'),
    (Join-Path $mavenRoot 'instaparse\instaparse\1.5.0\instaparse-1.5.0.jar')
)
foreach ($path in $classpathParts) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Layla generator dependency not found: $path" }
}
$classpath = [string]::Join([IO.Path]::PathSeparator, $classpathParts)

if ($Task -eq 'test') {
    & java -cp $classpath clojure.main -m worldofcake.laylagen.test-runner
    exit $LASTEXITCODE
}

$arguments = @{ App = $App; Target = $Target; Classpath = $classpath }
if ($Task -eq 'check') { $arguments.Check = $true }
& (Join-Path $repoRoot 'generate.ps1') @arguments
exit $LASTEXITCODE
