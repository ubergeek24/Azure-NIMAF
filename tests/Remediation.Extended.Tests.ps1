BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../modules/Remediation.psm1') -Force
 function New-RemediationInput {
  $run=Join-Path $TestDrive ([guid]::NewGuid().ToString('N')); New-Item $run -ItemType Directory | Out-Null
  return $run
 }
 function Invoke-RemediationFixture { param([string]$Run)
  $out=Join-Path $Run 'out'; $path=Export-NimafRemediation -InventoryRun $Run -OutputDirectory $out
  return @(Import-Csv $path)
 }
}
Describe 'Remediation extended coverage' {
 It 'Produces header-only CSV for no evidence' {
  $run=New-RemediationInput; $out=Join-Path $run 'out'
  $path=Export-NimafRemediation $run $out
  (Get-Content $path -TotalCount 1) | Should -Match '^FindingId,SubscriptionId'
 }
 It 'Creates High recommendation for Unknown confidence' {
  $run=New-RemediationInput
  @([pscustomobject]@{SubscriptionId='s1';Category='Subnets';Confidence='Unknown';Matched=0;ARGOnly=1;ServiceOnly=0;Failures=1}) | Export-Csv (Join-Path $run 'ReconciliationConfidence.csv')
  $r=Invoke-RemediationFixture $run; $r[0].Priority | Should -Be 'High'; $r[0].AutoRemediate | Should -Be 'No'
 }
 It 'Creates Medium recommendation for Moderate confidence' {
  $run=New-RemediationInput
  @([pscustomobject]@{SubscriptionId='s1';Category='Peerings';Confidence='Moderate';Matched=1;ARGOnly=1;ServiceOnly=0;Failures=0}) | Export-Csv (Join-Path $run 'ReconciliationConfidence.csv')
  (Invoke-RemediationFixture $run)[0].Priority | Should -Be 'Medium'
 }
 It 'Creates Medium recommendation for Low confidence' {
  $run=New-RemediationInput
  @([pscustomobject]@{SubscriptionId='s1';Category='Subnets';Confidence='Low';Matched=0;ARGOnly=2;ServiceOnly=0;Failures=0}) | Export-Csv (Join-Path $run 'ReconciliationConfidence.csv')
  (Invoke-RemediationFixture $run)[0].Priority | Should -Be 'Medium'
 }
 It 'Does not recommend on High confidence' {
  $run=New-RemediationInput
  @([pscustomobject]@{SubscriptionId='s1';Category='Subnets';Confidence='High'}) | Export-Csv (Join-Path $run 'ReconciliationConfidence.csv')
  @(Invoke-RemediationFixture $run).Count | Should -Be 0
 }
 It 'Treats missing observation as a verification task, not deletion' {
  $run=New-RemediationInput
  @([pscustomobject]@{SubscriptionId='s1';Type='microsoft.network/virtualnetworks';ResourceId='/resource/1';Change='MissingInCurrentObservation'}) | Export-Csv (Join-Path $run 'ResourceChanges.csv')
  $r=Invoke-RemediationFixture $run; $r[0].Finding | Should -Match 'missing from current observation'; $r[0].AutoRemediate | Should -Be 'No'
 }
 It 'Aggregates collection, confidence, and trend findings' {
  $run=New-RemediationInput
  @([pscustomobject]@{SubscriptionId='s1';Category='Subnets';Status='CollectionFailed'}) | Export-Csv (Join-Path $run 'CombinedCoverage.csv')
  @([pscustomobject]@{SubscriptionId='s1';Category='Peerings';Confidence='Unknown';Matched=0;ARGOnly=0;ServiceOnly=0;Failures=1}) | Export-Csv (Join-Path $run 'ReconciliationConfidence.csv')
  @([pscustomobject]@{SubscriptionId='s1';Type='vnet';ResourceId='/resource/1';Change='MissingInCurrentObservation'}) | Export-Csv (Join-Path $run 'ResourceChanges.csv')
  $r=Invoke-RemediationFixture $run; $r.Count | Should -Be 3; @($r|Where-Object AutoRemediate -ne 'No').Count | Should -Be 0
 }
}
