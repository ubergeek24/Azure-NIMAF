# Staging repository validation runbook

Status: NOT EXECUTED. Requires an authorized GitHub staging repository.

1. Create an isolated staging repository with no Azure secrets or tenant data.
2. Merge this patch into the full v3.3 repo. Replace its release.yml with release-attested.yml to avoid duplicate tag-triggered releases.
3. Confirm staging repository plan supports artifact attestations. Private/internal repositories require GitHub Enterprise Cloud for attestations.
4. Protect main and configure `production-release` environment with required reviewers.
5. Push a feature branch and open PR. Confirm Ubuntu/Windows coverage jobs and new critical-path Pester tests run.
6. Review coverage.xml, pester.xml and coverage-summary.json. Record actual coverage; do not claim increase until measured.
7. Merge approved changes and create a test tag such as v3.4.0-rc.1 only if workflow is adjusted to accept prerelease tags; otherwise use an isolated semantic test tag v3.4.0.
8. Confirm environment approval, attestation creation, GitHub Release assets and SHA256SUMS.txt.
9. Download ZIP and run `gh attestation verify <ZIP> -R OWNER/REPO`; compare SHA256 checksum.
10. Test rollback by selecting a previous approved tag, verifying its artifact and performing a restricted offline smoke test.
11. Save workflow run URLs, coverage figures, attestation verification output, release ID, test results and reviewer approval as evidence.

No GitHub staging workflow has been run by this package generation.
