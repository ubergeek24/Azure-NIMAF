[CmdletBinding()]param([Parameter(Mandatory)][string]$InventoryRun,[switch]$Reconcile)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'modules/Normalize.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'modules/Reconcile.psm1') -Force
foreach($folder in @(Get-ChildItem $InventoryRun -Directory)){
 $raw=Join-Path $folder.FullName 'RawResourceGraph.json';if(-not (Test-Path $raw)){continue}
 $normalized=Join-Path $folder.FullName 'normalized';Export-NimafNormalized -RawJson $raw -OutputDirectory $normalized
 if($Reconcile){
  $dest=Join-Path $folder.FullName 'reconciliation';$null=Invoke-NimafReconciliation -VNetCsv (Join-Path $folder.FullName 'VirtualNetworks.csv') -OutputDirectory $dest
  foreach($kind in @('subnet','peering')){$file=Join-Path $normalized ($(if($kind -eq 'subnet'){'Subnets.csv'}else{'Peerings.csv'}));if((Get-Content $file -TotalCount 1) -ne 'NoRows'){$null=Compare-NimafChildren -NormalizedCsv $file -ServiceCsv (Join-Path $dest 'ServiceAPIObservations.csv') -Kind $kind -OutputCsv (Join-Path $dest "$kind-Comparison.csv")}}
 }
}
