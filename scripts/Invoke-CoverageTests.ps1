$ErrorActionPreference='Stop'
Import-Module Pester -MinimumVersion 5.0
New-Item artifacts -ItemType Directory -Force | Out-Null
$c=New-PesterConfiguration
$c.Run.Path=@(Get-ChildItem tests -Filter '*.Tests.ps1' | Where-Object Name -NotLike '*.Live.Tests.ps1' | ForEach-Object FullName)
$c.Run.PassThru=$true
$c.TestResult.Enabled=$true
$c.TestResult.OutputPath='artifacts/pester.xml'
$c.TestResult.OutputFormat='NUnitXml'
$c.CodeCoverage.Enabled=$true
$c.CodeCoverage.Path=@(Get-ChildItem modules -Filter '*.psm1' | ForEach-Object FullName)
$c.CodeCoverage.OutputPath='artifacts/coverage.xml'
$c.CodeCoverage.OutputFormat='JaCoCo'
$r=Invoke-Pester -Configuration $c
$coverage=$r.CodeCoverage
$percentage=if($coverage.CommandsAnalyzedCount -gt 0){100*$coverage.CommandsExecutedCount/$coverage.CommandsAnalyzedCount}else{0}
[pscustomobject]@{CoveragePercent=[math]::Round($percentage,2);Analyzed=$coverage.CommandsAnalyzedCount;Executed=$coverage.CommandsExecutedCount;FailedTests=$r.FailedCount} | ConvertTo-Json | Set-Content artifacts/coverage-summary.json
if($r.FailedCount -gt 0 -or $r.PassedCount -eq 0 -or $percentage -lt 60){exit 1}
