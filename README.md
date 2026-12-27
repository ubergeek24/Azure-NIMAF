# Azure-NIMAF consolidated repository (development build)

VS Code-ready, read-only Azure network inventory and reporting scaffold.

## Setup
1. Open `Azure-NIMAF.code-workspace` in VS Code.
2. Install PowerShell 7, Azure CLI, Pester 5+, and the PowerShell VS Code extension.
3. Set tenant ID, management group ID, subscriptions and regions in `config/`.
4. `Invoke-Pester ./tests -ExcludeTag Live -Output Detailed`
5. `az login --tenant <TENANT_ID>` and `az extension add --name resource-graph`.
6. `./Invoke-AzureNetworkInventory.ps1`
7. `./Invoke-NimafPostProcess.ps1 -InventoryRun <RUN_FOLDER> -Reconcile`
8. `./Invoke-NimafCombinedCoverage.ps1 -InventoryRun <RUN_FOLDER>`
9. `./Invoke-NimafReporting.ps1 -CurrentRun <RUN_FOLDER> -PreviousRun <OLDER_RUN_FOLDER>`
10. Open `dashboard/combined-coverage.html`, select coverage/confidence CSVs, choose Export to PDF and Save as PDF.

## Live test
Set `NIMAF_LIVE_TESTS=1` and `NIMAF_TEST_SUBSCRIPTION=<GUID>` in the environment before running `Invoke-Pester ./tests/EndToEnd.Live.Tests.ps1`.

## Important limitations
This is a consolidated development build, **not a verified production-ready platform**. Resource Graph coverage of child resources is incomplete; service-specific reconciliation currently targets subnets and peerings. Forecasting, migration analytics, full accessibility verification, DNS record sets and effective routes require further implementation. Static role JSON does not prove effective authorization. Sample outputs are synthetic. No PowerShell runtime execution has been verified here.
