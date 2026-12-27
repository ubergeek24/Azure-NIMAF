[CmdletBinding()]param([Parameter(Mandatory)][string]$CurrentRun,[string]$PreviousRun)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'modules/Trends.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'modules/Remediation.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'modules/Coverage.psm1') -Force
$null=Export-NimafCombinedCoverage -InventoryRun $CurrentRun
if($PreviousRun){$null=Export-NimafCombinedCoverage -InventoryRun $PreviousRun; $null=Compare-NimafRuns -PreviousRun $PreviousRun -CurrentRun $CurrentRun -OutputDirectory $CurrentRun}
Export-NimafRemediation -InventoryRun $CurrentRun -OutputDirectory $CurrentRun
