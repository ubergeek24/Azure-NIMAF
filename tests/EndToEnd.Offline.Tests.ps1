BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../modules/Inventory.psm1') -Force
 Import-Module (Join-Path $PSScriptRoot '../modules/Normalize.psm1') -Force
 Import-Module (Join-Path $PSScriptRoot '../modules/Reconcile.psm1') -Force
 Import-Module (Join-Path $PSScriptRoot '../modules/Coverage.psm1') -Force
}
Describe 'End-to-end offline fixture' {
 It 'Normalizes subnet and peering from Resource Graph-style JSON' {
  $dir=Join-Path ([IO.Path]::GetTempPath()) ('nimaf-e2e-'+[guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $dir|Out-Null
  $fixture=@([pscustomobject]@{id='/subscriptions/s1/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/vnet';name='vnet';type='microsoft.network/virtualnetworks';properties=@{subnets=@(@{id='subnet-1';name='app';properties=@{addressPrefix='10.0.1.0/24'}});virtualNetworkPeerings=@(@{id='peering-1';name='hub';properties=@{peeringState='Connected'}})}})
  $fixture|ConvertTo-Json -Depth 30|Set-Content (Join-Path $dir 'raw.json')
  Export-NimafNormalized -RawJson (Join-Path $dir 'raw.json') -OutputDirectory (Join-Path $dir 'norm')
  @(Import-Csv (Join-Path $dir 'norm/Subnets.csv')).Count|Should -Be 1
  @(Import-Csv (Join-Path $dir 'norm/Peerings.csv')).Count|Should -Be 1
  [pscustomobject]@{Kind='subnet';ResourceId='subnet-1';VNetId=$fixture[0].id;Status='ServiceAPIObserved'}|Export-Csv (Join-Path $dir 'service.csv') -NoTypeInformation
  $r=@(Compare-NimafChildren -NormalizedCsv (Join-Path $dir 'norm/Subnets.csv') -ServiceCsv (Join-Path $dir 'service.csv') -Kind subnet -OutputCsv (Join-Path $dir 'comp.csv'))
  $r[0].Status|Should -Be 'Matched'
  Remove-Item $dir -Recurse -Force
 }
 It 'Preserves Unknown confidence without observations' {
  (Get-NimafConfidence -Matched 0 -ArgOnly 0 -ServiceOnly 0 -NotVerified 0 -Failures 0).Confidence|Should -Be 'Unknown'
 }
 It 'Prevents data-plane permissions in inventory role' {
  $r=Get-Content (Join-Path $PSScriptRoot '../rbac/Azure-NIMAF-Inventory-Reader.json') -Raw|ConvertFrom-Json
  @($r.DataActions).Count|Should -Be 0
  @($r.Actions|Where-Object {$_ -match '/(write|delete|action)$'}).Count|Should -Be 0
 }
}
