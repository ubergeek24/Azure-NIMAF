param([Parameter(Mandatory)][string]$InventoryRun)
Import-Module (Join-Path $PSScriptRoot 'modules/Coverage.psm1') -Force
Export-NimafCombinedCoverage -InventoryRun $InventoryRun | Out-Null
