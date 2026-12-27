# Azure-NIMAF staging validation evidence

**Release candidate:** TBD  
**Repository:** TBD  
**Commit SHA:** TBD  
**Test date/time (UTC):** TBD  
**Tester:** TBD  
**Approver:** TBD

## Test evidence
| ID | Check | Expected | Actual | Pass/Fail/Blocked | Evidence link |
|---|---|---|---|---|---|
| STG-01 | Ubuntu Pester | All critical tests pass | Not run | Blocked | |
| STG-02 | Windows Pester | All critical tests pass | Not run | Blocked | |
| STG-03 | Coverage | Meets approved threshold | Not measured | Blocked | |
| STG-04 | RBAC | Read allowed, mutation not granted | Not run | Blocked | |
| STG-05 | Subscription scope | Expected IDs visible | Not run | Blocked | |
| STG-06 | ARG inventory | Query succeeds | Not run | Blocked | |
| STG-07 | Subnet reconciliation | Matches reviewed sample | Not run | Blocked | |
| STG-08 | Failure handling | Denied scopes marked incomplete | Not run | Blocked | |
| STG-09 | Release checksum | SHA-256 matches | Not run | Blocked | |
| STG-10 | Attestation | Signature/provenance verifies | Not run | Blocked | |
| STG-11 | Dashboard/PDF | Reviewed manually | Not run | Blocked | |
| STG-12 | Rollback | Previous approved version restored | Not run | Blocked | |

## Findings and decisions
- Critical defects:
- High-priority defects:
- Known limitations:
- Accepted risks:
- Remediation owners and dates:
- Security approval:
- Operations approval:
- Release decision: HOLD / APPROVE

## Evidence references
- GitHub Actions run:
- Pester NUnit XML:
- JaCoCo coverage XML:
- Coverage summary JSON:
- SHA256SUMS.txt:
- Attestation verification output:
- Azure subscription visibility report:
- Redacted collection logs:
