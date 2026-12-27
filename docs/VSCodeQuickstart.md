# VS Code quickstart

1. Extract the repository ZIP and open `Azure-NIMAF.code-workspace` in VS Code.
2. Install the recommended PowerShell extension and PowerShell 7+, Azure CLI, and Pester 5+.
3. Update tenant, management group and subscription scope configuration.
4. Run **Terminal > Run Task > NIMAF: Static Validate**, then **NIMAF: Run Pester**.
5. Authenticate with `az login --tenant <TENANT_ID>` and install `resource-graph` extension if necessary.
6. Run **NIMAF: Discover**; then normalize, reconcile, and aggregate.
7. Run `./Invoke-NimafReporting.ps1 -CurrentRun <new-run> -PreviousRun <old-run>`.
8. Open `dashboard/combined-coverage.html`, select generated CSV files and choose **Export to PDF**. In Edge choose **Save as PDF** in print destination.

## Security and implementation maturity
This repository is an integrated engineering scaffold. It is not a fully completed or Azure-tested enterprise inventory platform. Service-specific coverage, complete forecasts, full remediation catalog, and automated PDF generation require additional implementation. Run Pester locally before trusting reports.
