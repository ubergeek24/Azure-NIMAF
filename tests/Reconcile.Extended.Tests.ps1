BeforeAll { Import-Module (Join-Path $PSScriptRoot '../modules/Reconcile.psm1') -Force }
Describe 'Compare-NimafChildren offline' {
 BeforeEach {
  $script:dir=Join-Path ([IO.Path]::GetTempPath()) ('nimaf-rec-'+[guid]::NewGuid().ToString('N'))
  New-Item $script:dir -ItemType Directory | Out-Null
  $script:normalized=Join-Path $script:dir 'normalized.csv'
  $script:service=Join-Path $script:dir 'service.csv'
  $script:output=Join-Path $script:dir 'comparison.csv'
  $script:base='/subscriptions/s/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/v1'
 }
 AfterEach { Remove-Item $script:dir -Recurse -Force }
 It 'Matches identical IDs ignoring case' {
  [pscustomobject]@{ResourceId="$script:base/subnets/S1";VNetId=$script:base} | Export-Csv $script:normalized -NoTypeInformation
  [pscustomobject]@{Kind='subnet';ResourceId="$script:base/subnets/s1";VNetId=$script:base;Status='ServiceAPIObserved'} | Export-Csv $script:service -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind subnet -OutputCsv $script:output)
  $r.Count | Should -Be 1
  $r[0].Status | Should -Be 'Matched'
 }
 It 'Classifies an ARG-only subnet' {
  [pscustomobject]@{ResourceId="$script:base/subnets/s1";VNetId=$script:base} | Export-Csv $script:normalized -NoTypeInformation
  [pscustomobject]@{Kind='peering';ResourceId='other';VNetId=$script:base;Status='ServiceAPIObserved'} | Export-Csv $script:service -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind subnet -OutputCsv $script:output)
  $r[0].Status | Should -Be 'ARGOnly'
 }
 It 'Classifies a service-only peering' {
  'ResourceId,VNetId' | Set-Content $script:normalized
  [pscustomobject]@{Kind='peering';ResourceId="$script:base/virtualNetworkPeerings/p1";VNetId=$script:base;Status='ServiceAPIObserved'} | Export-Csv $script:service -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind peering -OutputCsv $script:output)
  $r[0].Status | Should -Be 'ServiceOnly'
 }
 It 'Marks matching VNet failures as NotVerified' {
  [pscustomobject]@{ResourceId="$script:base/subnets/s1";VNetId=$script:base} | Export-Csv $script:normalized -NoTypeInformation
  [pscustomobject]@{Kind='subnet';ResourceId='';VNetId=$script:base;Status='CollectionFailed'} | Export-Csv $script:service -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind subnet -OutputCsv $script:output)
  $r[0].Status | Should -Be 'NotVerified'
 }
 It 'Does not apply another VNet failure to this VNet' {
  [pscustomobject]@{ResourceId="$script:base/subnets/s1";VNetId=$script:base} | Export-Csv $script:normalized -NoTypeInformation
  [pscustomobject]@{Kind='subnet';ResourceId='';VNetId='another-vnet';Status='CollectionFailed'} | Export-Csv $script:service -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind subnet -OutputCsv $script:output)
  $r[0].Status | Should -Be 'ARGOnly'
 }
 It 'Ignores observations of the other kind' {
  'ResourceId,VNetId' | Set-Content $script:normalized
  [pscustomobject]@{Kind='peering';ResourceId='p1';VNetId=$script:base;Status='ServiceAPIObserved'} | Export-Csv $script:service -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind subnet -OutputCsv $script:output)
  $r.Count | Should -Be 0
  (Get-Content $script:output -Raw).Trim() | Should -Be 'Kind,ResourceId,Status'
 }
 It 'Writes comparison CSV rows' {
  [pscustomobject]@{ResourceId="$script:base/subnets/s1";VNetId=$script:base} | Export-Csv $script:normalized -NoTypeInformation
  'Kind,ResourceId,VNetId,Status' | Set-Content $script:service
  $null=Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind subnet -OutputCsv $script:output
  @(Import-Csv $script:output).Count | Should -Be 1
 }
 It 'Rejects an invalid resource kind' {
  { Compare-NimafChildren -NormalizedCsv $script:normalized -ServiceCsv $script:service -Kind gateway -OutputCsv $script:output } | Should -Throw
 }
}
