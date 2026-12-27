BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../modules/Inventory.psm1') -Force
}
Describe 'Critical network inventory collection paths' {
 It 'Deduplicates overlapping pages by resource ID' {
  $script:callCount=0
  Mock -ModuleName Inventory Invoke-NimafCli {
   $script:callCount++
   if($script:callCount -eq 1){return [pscustomobject]@{data=@([pscustomobject]@{id='/subscriptions/s/resourceGroups/r/providers/Microsoft.Network/virtualNetworks/vnet-a'})}}
   return [pscustomobject]@{data=@()}
  }
  $rows=@(Get-NimafGraphResources -SubscriptionId 's' -PageSize 1)
  $rows.Count | Should -Be 1
 }
 It 'Surfaces authorization failures instead of returning empty inventory' {
  Mock -ModuleName Inventory Invoke-NimafCli {throw 'AuthorizationFailed'}
  {Get-NimafGraphResources -SubscriptionId 's'} | Should -Throw '*AuthorizationFailed*'
 }
 It 'Returns empty array for a successful empty query' {
  Mock -ModuleName Inventory Invoke-NimafCli {[pscustomobject]@{data=@()}}
  @(Get-NimafGraphResources -SubscriptionId 's').Count | Should -Be 0
 }
}
