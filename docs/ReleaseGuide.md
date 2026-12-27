# Release guide
1. Copy this patch into the Azure-NIMAF v3.2 repository, preserving its existing modules and tests.
2. Protect main and require coverage CI; create `production-release` GitHub environment with reviewers.
3. Review Pester XML, JaCoCo XML and JSON coverage summary. Initial gate is 60%, a proposed baseline, not production assurance.
4. Tag an approved commit: `git tag -a v3.3.0 -m "Azure-NIMAF v3.3.0"` then `git push origin v3.3.0`.
5. Release workflow packages repository source and SHA-256 checksum after tests and environment approval.
6. Do not commit secrets or tenant inventory into repository. Release assets are public if repository release visibility is public.
7. No automatic Azure deployment is performed.
