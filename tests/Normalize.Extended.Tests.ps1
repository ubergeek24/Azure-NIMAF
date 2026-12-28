BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../modules/Normalize.psm1') -Force
 function New-NormalizeFixture {
  param([string]$Type,[object]$Properties)
  $raw=Join-Path $TestDrive 'raw.json'; $out=Join-Path $TestDrive 'normalized'
  @([pscustomobject]@{id='/resource/one';type=$Type;properties=$Properties}) | ConvertTo-Json -Depth 30 | Set-Content $raw
  Export-NimafNormalized -RawJson $raw -OutputDirectory $out
  return $out
 }
}
Describe 'Normalize extended coverage' {
 It 'Exports NSG rule properties' {
  $p=@{securityRules=@(@{name='AllowHttps';properties=@{priority=100;access='Allow';direction='Inbound'}})}
  $out=New-NormalizeFixture 'microsoft.network/networksecuritygroups' $p
  $r=Import-Csv (Join-Path $out 'NSGRules.csv'); $r.Rule | Should -Be 'AllowHttps'; $r.Priority | Should -Be '100'
 }
 It 'Preserves NSG rule JSON' {
  $p=@{securityRules=@(@{name='Deny';properties=@{priority=200;access='Deny';direction='Outbound'}})}
  $out=New-NormalizeFixture 'microsoft.network/networksecuritygroups' $p
  ((Import-Csv (Join-Path $out 'NSGRules.csv')).PropertiesJson | ConvertFrom-Json).access | Should -Be 'Deny'
 }
 It 'Exports route prefix and next hop' {
  $p=@{routes=@(@{name='default';properties=@{addressPrefix='0.0.0.0/0';nextHopType='VirtualAppliance';nextHopIpAddress='10.0.0.4'}})}
  $out=New-NormalizeFixture 'microsoft.network/routetables' $p
  $r=Import-Csv (Join-Path $out 'UDRRoutes.csv'); $r.Prefix | Should -Be '0.0.0.0/0'; $r.NextHopIP | Should -Be '10.0.0.4'
 }
 It 'Exports multiple UDR routes' {
  $p=@{routes=@(@{name='a';properties=@{addressPrefix='10.0.0.0/8';nextHopType='None'}},@{name='b';properties=@{addressPrefix='0.0.0.0/0';nextHopType='Internet'}})}
  $out=New-NormalizeFixture 'microsoft.network/routetables' $p
  @(Import-Csv (Join-Path $out 'UDRRoutes.csv')).Count | Should -Be 2
 }
 It 'Exports firewall rule collection JSON' {
  $p=@{ruleCollections=@(@{name='rc1';rules=@(@{name='rule1';ruleType='NetworkRule'})})}
  $out=New-NormalizeFixture 'microsoft.network/firewallpolicies/rulecollectiongroups' $p
  $r=Import-Csv (Join-Path $out 'FirewallRuleCollections.csv'); $r.Collection | Should -Be 'rc1'; $r.RulesJson | Should -Match 'rule1'
 }
 It 'Exports private DNS virtual network link' {
  $p=@{virtualNetworkLinks=@(@{name='link1';properties=@{virtualNetwork=@{id='/vnets/v1'}}})}
  $out=New-NormalizeFixture 'microsoft.network/privatednszones' $p
  (Import-Csv (Join-Path $out 'PrivateDNSLinks.csv')).VNetId | Should -Be '/vnets/v1'
 }
 It 'Exports subnet delegations' {
  $p=@{subnets=@(@{id='/subnets/s1';name='s1';properties=@{delegations=@(@{properties=@{serviceName='Microsoft.Web/serverFarms'}})}})}
  $out=New-NormalizeFixture 'microsoft.network/virtualnetworks' $p
  (Import-Csv (Join-Path $out 'Delegations.csv')).ServiceName | Should -Be 'Microsoft.Web/serverFarms'
 }
 It 'Exports subnet service endpoints' {
  $p=@{subnets=@(@{id='/subnets/s1';name='s1';properties=@{serviceEndpoints=@(@{service='Microsoft.Storage'})}})}
  $out=New-NormalizeFixture 'microsoft.network/virtualnetworks' $p
  (Import-Csv (Join-Path $out 'ServiceEndpoints.csv')).Service | Should -Be 'Microsoft.Storage'
 }
}
