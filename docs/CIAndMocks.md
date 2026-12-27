# CI and offline Azure response fixtures

CI triggers on push, pull request, and manual dispatch. It runs PowerShell 7 Pester tests on Ubuntu and Windows. It does not authenticate to Azure or deploy resources. The `GITHUB_TOKEN` has only `contents: read`.

Run locally:

```powershell
./scripts/Invoke-OfflineTests.ps1
```

Fixtures:
- `tests/fixtures/graph-page1.json`: synthetic VNet and NSG, including nested properties.
- `tests/fixtures/graph-empty.json`: end of pagination.
- `tests/fixtures/graph-error.json`: synthetic authorization denial.

Mocking is performed at the `Invoke-NimafCli` function boundary, so tests cannot accidentally call the real Azure CLI.

The mock tests are not substitutes for live integration tests. Verify PowerShell test behavior and workflow execution in your own CI environment before production approval.

References:
- GitHub PowerShell CI: https://docs.github.com/en/actions/tutorials/build-and-test-code/powershell
- Pester CI: https://pester.dev/tutorial/ci/github-actions
