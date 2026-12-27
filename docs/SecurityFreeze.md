# v3.4 engineering baseline: security review and freeze

## High-priority release hardening
1. Replace mutable action tags with verified full commit SHAs before production use.
2. Require protected release tags and release-environment reviewer approval.
3. Use explicit packaging allowlist; exclude outputs, tenant inventory, secrets, credentials and test artifacts.
4. Validate checksum AND signed attestation for the downloaded release artifact.
5. Keep release permissions scoped to the publishing job only.
6. Ensure only one tag-triggered release workflow is enabled.
7. Require passing critical-path tests independently of overall coverage percentage.
8. Review GitHub plan eligibility for private/internal repository attestations.

## Local verification
```powershell
./scripts/Test-NimafReleaseChecksum.ps1 -ArchivePath './Azure-NIMAF-v3.4.0.zip' -ChecksumFile './SHA256SUMS.txt'
```
Then verify provenance with GitHub CLI:
```bash
gh attestation verify Azure-NIMAF-v3.4.0.zip -R OWNER/REPO
```
A checksum alone cannot establish the publisher's identity; the checksum manifest must be obtained from a trusted release source.

## Freeze rule
Do not add features before first approved Azure inventory smoke test. Fix only blockers, security defects and inaccurate outputs. Capture enhancement requests in backlog.
