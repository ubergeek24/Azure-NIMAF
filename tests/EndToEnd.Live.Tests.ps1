# Explicit opt-in only. This test never modifies Azure resources.
Describe 'Azure live read-only smoke test' -Tag 'Live' {
 It 'Can query Resource Graph when explicitly enabled' -Skip:($env:NIMAF_LIVE_TESTS -ne '1') {
  Import-Module (Join-Path $PSScriptRoot '../modules/Inventory.psm1') -Force
  if(-not $env:NIMAF_TEST_SUBSCRIPTION){throw 'Set NIMAF_TEST_SUBSCRIPTION'}
  { $null=Get-NimafGraphResources -SubscriptionId $env:NIMAF_TEST_SUBSCRIPTION }|Should -Not -Throw
 }
}
