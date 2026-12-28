BeforeAll { Import-Module (Join-Path $PSScriptRoot '../modules/Phase0.Common.psm1') -Force
 function New-RoleFile {param([object]$Role)
  $path=Join-Path $TestDrive ([guid]::NewGuid().ToString('N')+'.json');$Role|ConvertTo-Json -Depth 10|Set-Content $path;return $path
 }
 function New-ValidRole {return @{Name='Reader';IsCustom=$true;Description='read';Actions=@('Microsoft.Network/*/read');NotActions=@();DataActions=@();AssignableScopes=@('/subscriptions/11111111-1111-4111-8111-111111111111')}}
}
Describe 'Phase 0 additional validation' {
 It 'Rejects invalid JSON' {
  $p=Join-Path $TestDrive 'invalid.json';'{invalid'|Set-Content $p
  (Test-NimafRoleDefinition $p).Passed | Should -BeFalse
 }
 It 'Rejects missing required property' {
  $r=New-ValidRole;$r.Remove('Actions');$p=New-RoleFile $r
  (Test-NimafRoleDefinition $p).Passed | Should -BeFalse
 }
 It 'Rejects management group placeholder' {
  $r=New-ValidRole;$r.AssignableScopes=@('/providers/Microsoft.Management/managementGroups/REPLACE_WITH_ROOT_MANAGEMENT_GROUP_ID')
  (Test-NimafRoleDefinition (New-RoleFile $r)).Issues | Should -Match 'placeholder'
 }
 It 'Flags explicit data-plane access' {
  $r=New-ValidRole;$r.DataActions=@('Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read')
  (Test-NimafRoleDefinition (New-RoleFile $r)).Passed | Should -BeFalse
 }
 It 'Rejects duplicate subscription IDs' {
  $p=Join-Path $TestDrive 'dupe.csv';@('SubscriptionId,Include','11111111-1111-4111-8111-111111111111,true','11111111-1111-4111-8111-111111111111,false')|Set-Content $p
  { Get-NimafScope $p } | Should -Throw '*Duplicate*'
 }
 It 'Rejects invalid Include values' {
  $p=Join-Path $TestDrive 'include.csv';@('SubscriptionId,Include','11111111-1111-4111-8111-111111111111,maybe')|Set-Content $p
  { Get-NimafScope $p } | Should -Throw '*Invalid Include*'
 }
}
