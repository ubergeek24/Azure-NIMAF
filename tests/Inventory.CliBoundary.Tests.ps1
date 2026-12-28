BeforeAll { Import-Module (Join-Path $PSScriptRoot '../modules/Inventory.psm1') -Force }
Describe 'Inventory CLI boundary' {
 It 'Parses successful CLI JSON' {
  InModuleScope Inventory {
   function az { $global:LASTEXITCODE=0; '{"data":[{"id":"/r1"}]}' }
   $r=Invoke-NimafCli -Arguments @('graph','query'); $r.data[0].id | Should -Be '/r1'
  }
 }
 It 'Throws on nonzero CLI exit' {
  InModuleScope Inventory {
   function az { $global:LASTEXITCODE=3; 'access denied' }
   { Invoke-NimafCli -Arguments @('graph','query') } | Should -Throw '*failed*'
  }
 }
 It 'Rejects an empty CLI response' {
  InModuleScope Inventory {
   function az { $global:LASTEXITCODE=0; '' }
   { Invoke-NimafCli -Arguments @('graph','query') } | Should -Throw '*Empty CLI response*'
  }
 }
 It 'Rejects malformed JSON' {
  InModuleScope Inventory {
   function az { $global:LASTEXITCODE=0; '{broken' }
   { Invoke-NimafCli -Arguments @('graph','query') } | Should -Throw
  }
 }
 It 'Preserves CLI argument context on failure' {
  InModuleScope Inventory {
   function az { $global:LASTEXITCODE=1; 'unauthorized' }
   { Invoke-NimafCli -Arguments @('network','vnet','list') } | Should -Throw '*network vnet list*'
  }
 }
}
