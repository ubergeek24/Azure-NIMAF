BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../modules/Inventory.psm1') -Force
 $fixture = Get-Content (Join-Path $PSScriptRoot 'fixtures/graph-page1.json') -Raw | ConvertFrom-Json -Depth 100
}
Describe 'Mock Azure Resource Graph collection' {
 BeforeEach {
  Mock -ModuleName Inventory Invoke-NimafCli {
   param($Arguments)
   if ($Arguments -contains '0') { return $fixture }
   return [pscustomobject]@{ data = @() }
  }
 }
 It 'Collects two resources and stops on an empty page' {
  $rows = @(Get-NimafGraphResources -SubscriptionId '00000000-0000-0000-0000-000000000001' -PageSize 2)
  $rows.Count | Should -Be 2
  $rows[0].id | Should -Match 'virtualNetworks'
  Should -Invoke Invoke-NimafCli -ModuleName Inventory -Times 2 -Exactly
 }
 It 'Fails safely when CLI reports an error' {
  Mock -ModuleName Inventory Invoke-NimafCli { throw 'AuthorizationFailed' }
  { Get-NimafGraphResources -SubscriptionId '00000000-0000-0000-0000-000000000001' } | Should -Throw '*AuthorizationFailed*'
 }
}
