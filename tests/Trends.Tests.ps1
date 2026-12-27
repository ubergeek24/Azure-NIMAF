BeforeAll {Import-Module (Join-Path $PSScriptRoot '../modules/Trends.psm1') -Force}
Describe 'Inventory trend comparison' {
 It 'Does not compute deltas when previous collection failed' {
  $base=Join-Path ([IO.Path]::GetTempPath()) ('nimaf-trends-'+[guid]::NewGuid().ToString('N'))
  $a=Join-Path $base 'old';$b=Join-Path $base 'new';$out=Join-Path $base 'report'
  New-Item -ItemType Directory -Force -Path $a,$b | Out-Null
  [pscustomobject]@{SubscriptionId='s1';Category='VirtualNetworks';Count=4;Status='Failed'} | Export-Csv (Join-Path $a 'CombinedCoverage.csv') -NoTypeInformation
  [pscustomobject]@{SubscriptionId='s1';Category='VirtualNetworks';Count=2;Status='GraphQuerySucceeded'} | Export-Csv (Join-Path $b 'CombinedCoverage.csv') -NoTypeInformation
  $r=@(Compare-NimafRuns -PreviousRun $a -CurrentRun $b -OutputDirectory $out)
  $r[0].Status | Should -Be 'NotComparable'
  $r[0].Delta | Should -Be ''
  Remove-Item $base -Recurse -Force
 }
}
