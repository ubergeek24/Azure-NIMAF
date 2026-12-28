BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../modules/Phase0.Common.psm1') -Force
}
Describe 'Phase0.Common' {
 It 'Imports and exports required functions' {
  Get-Command Test-NimafRoleDefinition -ErrorAction Stop | Should -Not -BeNullOrEmpty
  Get-Command Get-NimafScope -ErrorAction Stop | Should -Not -BeNullOrEmpty
 }
 It 'Accepts valid read-only role' {
  $p=Join-Path $TestDrive 'role.json'
  @{Name='Test';IsCustom=$true;Description='test';Actions=@('Microsoft.Network/*/read');NotActions=@();DataActions=@();AssignableScopes=@('/subscriptions/11111111-1111-4111-8111-111111111111')} | ConvertTo-Json | Set-Content $p
  (Test-NimafRoleDefinition $p).Passed | Should -BeTrue
 }
 It 'Rejects privileged actions' {
  $p=Join-Path $TestDrive 'bad.json'
  @{Name='Test';IsCustom=$true;Description='test';Actions=@('*');NotActions=@();DataActions=@();AssignableScopes=@('/subscriptions/11111111-1111-4111-8111-111111111111')} | ConvertTo-Json | Set-Content $p
  (Test-NimafRoleDefinition $p).Passed | Should -BeFalse
 }
 It 'Filters included subscriptions' {
  $p=Join-Path $TestDrive 'scope.csv'
  @('SubscriptionId,Include','11111111-1111-4111-8111-111111111111,true','22222222-2222-4222-8222-222222222222,false') | Set-Content $p
  @(Get-NimafScope $p).Count | Should -Be 1
 }
 It 'Rejects invalid subscription IDs' {
  $p=Join-Path $TestDrive 'bad.csv'
  @('SubscriptionId,Include','not-a-guid,true') | Set-Content $p
  { Get-NimafScope $p } | Should -Throw
 }
}
