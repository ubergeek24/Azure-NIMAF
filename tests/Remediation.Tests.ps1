BeforeAll {Import-Module (Join-Path $PSScriptRoot '../modules/Remediation.psm1') -Force}
Describe 'Remediation recommendations' {
 It 'Creates a recommendation for collection failure without automatic modification' {
  $dir=Join-Path ([IO.Path]::GetTempPath()) ('nimaf-rem-'+[guid]::NewGuid().ToString('N'));New-Item $dir -ItemType Directory | Out-Null
  [pscustomobject]@{SubscriptionId='s1';Category='VirtualNetworks';Status='Failed'} | Export-Csv (Join-Path $dir 'CombinedCoverage.csv') -NoTypeInformation
  $path=Export-NimafRemediation -InventoryRun $dir -OutputDirectory $dir
  $r=Import-Csv $path
  $r[0].AutoRemediate | Should -Be 'No'
  $r[0].Priority | Should -Be 'Critical'
  Remove-Item $dir -Recurse -Force
 }
}
