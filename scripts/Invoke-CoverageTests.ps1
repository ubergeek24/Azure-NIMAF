$ErrorActionPreference = 'Stop'

$RepositoryRoot = Split-Path -Parent $PSScriptRoot

$ArtifactsPath = Join-Path $RepositoryRoot 'artifacts'

New-Item -ItemType Directory `
    -Path $ArtifactsPath `
    -Force | Out-Null
$PesterVersion = if ($env:PESTER_VERSION) {
    $env:PESTER_VERSION
}
else {
    '6.3.0'
}
Import-Module Pester -RequiredVersion $PesterVersion -ErrorAction Stop
$c=New-PesterConfiguration
$TestsPath = Join-Path $RepositoryRoot 'tests'

$c.Run.Path = @(
    Get-ChildItem -LiteralPath $TestsPath -Filter '*.Tests.ps1' -File |
        Where-Object Name -NotLike '*.Live.Tests.ps1' |
        ForEach-Object FullName
)
$c.Run.PassThru=$true
$c.TestResult.Enabled=$true
$c.TestResult.OutputPath = Join-Path $ArtifactsPath 'pester.xml'
$c.TestResult.OutputFormat='NUnitXml'
$c.CodeCoverage.Enabled=$true
$ModulesPath = Join-Path $RepositoryRoot 'modules'

$c.CodeCoverage.Path = @(
    Get-ChildItem -LiteralPath $ModulesPath -Filter '*.psm1' -File |
        ForEach-Object FullName
)
$c.CodeCoverage.OutputPath = Join-Path $ArtifactsPath 'coverage.xml'

$c.CodeCoverage.OutputFormat='JaCoCo'
$r=Invoke-Pester -Configuration $c
$MinimumCoverage = 95

if ($null -eq $r) {
    throw 'Pester returned no execution result.'
}

$coverage = $r.CodeCoverage

if ($null -eq $coverage -or
    $coverage.CommandsAnalyzedCount -le 0) {
    throw 'Coverage instrumentation produced no analyzed commands.'
}

$analyzed = [int]$coverage.CommandsAnalyzedCount
$executed = [int]$coverage.CommandsExecutedCount

if ($executed -lt 0 -or $executed -gt $analyzed) {
    throw 'Coverage instrumentation returned inconsistent command counts.'
}

$percentage = 100.0 * $executed / $analyzed

$summary = [pscustomobject]@{
    CoveragePercent = [math]::Round($percentage, 2)
    Analyzed        = $analyzed
    Executed        = $executed
    FailedTests     = [int]$r.FailedCount
}

$summaryPath = Join-Path $ArtifactsPath 'coverage-summary.json'

$summary |
    ConvertTo-Json |
    Set-Content -LiteralPath $summaryPath -Encoding utf8

if ($r.Result -ne 'Passed') {
    throw "Pester execution was unsuccessful: $($r.Result)"
}

if ($r.FailedCount -gt 0 -or $r.PassedCount -le 0) {
    throw "Pester tests failed. Passed=$($r.PassedCount); Failed=$($r.FailedCount)"
}

if ($percentage -lt $MinimumCoverage) {
    throw "Coverage $([math]::Round($percentage, 2))% is below the required $MinimumCoverage%."
}

Write-Host "Coverage gate PASSED: $([math]::Round($percentage, 2))% >= $MinimumCoverage%"