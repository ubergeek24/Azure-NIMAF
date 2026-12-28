[CmdletBinding()]param()
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$artifactDir = Join-Path $root 'artifacts'
New-Item -ItemType Directory -Path $artifactDir -Force | Out-Null
if ($env:PESTER_VERSION) {
    Import-Module Pester -RequiredVersion $env:PESTER_VERSION -Force -ErrorAction Stop
} else {
    if ($env:PESTER_VERSION) {
    Import-Module Pester -RequiredVersion $env:PESTER_VERSION -Force -ErrorAction Stop
} else {
    Import-Module Pester -MinimumVersion 5.0 -ErrorAction Stop
}
}
$files = @(Get-ChildItem (Join-Path $root 'tests') -Filter '*.Tests.ps1' | Where-Object { $_.Name -notlike '*.Live.Tests.ps1' } | Select-Object -ExpandProperty FullName)
if (-not $files.Count) { throw 'No offline tests found.' }
$config = New-PesterConfiguration
$config.Run.Path = $files
$config.Run.PassThru = $true
$config.Output.Verbosity = 'Detailed'
$config.TestResult.Enabled = $true
$config.TestResult.OutputFormat = 'NUnitXml'
$config.TestResult.OutputPath = Join-Path $artifactDir 'pester-results.xml'
$result = Invoke-Pester -Configuration $config
if ($result.FailedCount -gt 0 -or $result.PassedCount -eq 0) { exit 1 }


