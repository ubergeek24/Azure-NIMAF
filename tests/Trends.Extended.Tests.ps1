BeforeAll { Import-Module (Join-Path $PSScriptRoot '../modules/Trends.psm1') -Force }
Describe 'Compare-NimafRuns snapshot changes' {
 BeforeEach {
  $script:base=Join-Path ([IO.Path]::GetTempPath()) ('nimaf-trends-ext-'+[guid]::NewGuid().ToString('N'))
  $script:previous=Join-Path $script:base 'previous'
  $script:current=Join-Path $script:base 'current'
  $script:reports=Join-Path $script:base 'reports'
  foreach($p in @($script:previous,$script:current,$script:reports)){New-Item $p -ItemType Directory -Force|Out-Null}
  $script:sub='sub1'
  $script:type='microsoft.network/virtualnetworks'
  $script:rid='/subscriptions/sub1/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/v1'
  foreach($p in @($script:previous,$script:current)){
   [pscustomobject]@{SubscriptionId=$script:sub;Category='VirtualNetworks';Count=1;Status='GraphQuerySucceeded'} | Export-Csv (Join-Path $p 'CombinedCoverage.csv') -NoTypeInformation
   [pscustomobject]@{SubscriptionId=$script:sub;Status='GraphQuerySucceeded'} | Export-Csv (Join-Path $p 'SubscriptionCollectionStatus.csv') -NoTypeInformation
   New-Item (Join-Path $p $script:sub) -ItemType Directory | Out-Null
  }
 }
 AfterEach {Remove-Item $script:base -Recurse -Force}
 It 'Calculates count deltas when both collection statuses succeed' {
  [pscustomobject]@{SubscriptionId=$script:sub;Category='VirtualNetworks';Count=3;Status='GraphQuerySucceeded'} | Export-Csv (Join-Path $script:current 'CombinedCoverage.csv') -NoTypeInformation
  $r=@(Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports)
  $r[0].Status | Should -Be 'Comparable'
  $r[0].Delta | Should -Be 2
 }
 It 'Does not claim a delta when current collection failed' {
  [pscustomobject]@{SubscriptionId=$script:sub;Category='VirtualNetworks';Count=0;Status='Failed'} | Export-Csv (Join-Path $script:current 'CombinedCoverage.csv') -NoTypeInformation
  $r=@(Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports)
  $r[0].Status | Should -Be 'NotComparable'
  $r[0].Delta | Should -Be ''
 }
 It 'Detects an observed addition' {
  '[]' | Set-Content (Join-Path $script:previous "$script:sub/RawResourceGraph.json")
  @([pscustomobject]@{id=$script:rid;type=$script:type;properties=@{value=1}}) | ConvertTo-Json -Depth 10 -AsArray | Set-Content (Join-Path $script:current "$script:sub/RawResourceGraph.json")
  $null=Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports
  @(Import-Csv (Join-Path $script:reports 'ResourceChanges.csv'))[0].Change | Should -Be 'AddedObserved'
 }
 It 'Detects a missing resource without asserting deletion' {
  @([pscustomobject]@{id=$script:rid;type=$script:type;properties=@{value=1}}) | ConvertTo-Json -Depth 10 -AsArray | Set-Content (Join-Path $script:previous "$script:sub/RawResourceGraph.json")
  '[]' | Set-Content (Join-Path $script:current "$script:sub/RawResourceGraph.json")
  $null=Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports
  @(Import-Csv (Join-Path $script:reports 'ResourceChanges.csv'))[0].Change | Should -Be 'MissingInCurrentObservation'
 }
 It 'Detects property changes' {
  @([pscustomobject]@{id=$script:rid;type=$script:type;properties=@{value=1}}) | ConvertTo-Json -Depth 10 -AsArray | Set-Content (Join-Path $script:previous "$script:sub/RawResourceGraph.json")
  @([pscustomobject]@{id=$script:rid;type=$script:type;properties=@{value=2}}) | ConvertTo-Json -Depth 10 -AsArray | Set-Content (Join-Path $script:current "$script:sub/RawResourceGraph.json")
  $null=Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports
  @(Import-Csv (Join-Path $script:reports 'ResourceChanges.csv'))[0].Change | Should -Be 'PropertiesChangedObserved'
 }
 It 'Does not report unchanged resource as changed' {
  $json=@([pscustomobject]@{id=$script:rid;type=$script:type;properties=@{value=1}}) | ConvertTo-Json -Depth 10 -AsArray
  foreach($p in @($script:previous,$script:current)){$json | Set-Content (Join-Path $p "$script:sub/RawResourceGraph.json")}
  $null=Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports
  @(Import-Csv (Join-Path $script:reports 'ResourceChanges.csv')).Count | Should -Be 0
 }
 It 'Marks resource differences NotVerified if collection status is missing' {
  @([pscustomobject]@{id=$script:rid;type=$script:type;properties=@{value=1}}) | ConvertTo-Json -Depth 10 -AsArray | Set-Content (Join-Path $script:previous "$script:sub/RawResourceGraph.json")
  '[]' | Set-Content (Join-Path $script:current "$script:sub/RawResourceGraph.json")
  Remove-Item (Join-Path $script:current 'SubscriptionCollectionStatus.csv')
  $null=Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports
  @(Import-Csv (Join-Path $script:reports 'ResourceChanges.csv'))[0].Change | Should -Be 'NotVerified'
 }
 It 'Skips resource comparison when a snapshot file is missing' {
  '[]' | Set-Content (Join-Path $script:previous "$script:sub/RawResourceGraph.json")
  $null=Compare-NimafRuns -PreviousRun $script:previous -CurrentRun $script:current -OutputDirectory $script:reports
  @(Import-Csv (Join-Path $script:reports 'ResourceChanges.csv')).Count | Should -Be 0
 }
}
