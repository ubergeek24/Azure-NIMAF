# Azure-NIMAF rollback and incident response

## Incident classification
- Critical: exposed credentials, unauthorized Azure mutations, published sensitive inventory.
- High: widespread failed discovery, corrupted snapshots, misleading executive reports.
- Moderate: isolated discovery or dashboard failures.

## Containment
1. Open incident ticket; record UTC timestamp, owner, affected subscriptions and release tag.
2. Pause scheduled collection and GitHub workflows. Do not delete evidence.
3. For suspected credential compromise, ask authorized security staff to revoke assignments and rotate credentials.
4. Preserve Azure Activity Logs, workflow logs, snapshot manifests, release hashes, and reports in approved storage.
5. Restrict access to suspect exports and notify report consumers.

## Rollback
1. Obtain incident commander and operations approval.
2. Select the last approved immutable release tag and verify SHA256SUMS.txt.
3. Restore that release to a separate directory, without overwriting incident evidence.
4. Restore approved configuration, tenant scope, and identity assignments.
5. Run offline tests and a restricted read-only smoke test on one approved subscription.
6. Rebuild dashboards from verified snapshots; flag invalid historical reports.
7. Gradually re-enable collection after security and operations sign-off.

## Exit criteria
- [ ] Root cause and affected scope documented
- [ ] Identity and RBAC reviewed
- [ ] Release checksum validated
- [ ] Tests and smoke collection passed
- [ ] Data quality and dashboard reconciled
- [ ] Security and operations sign-off obtained
- [ ] Follow-up owner and due date assigned

## Record template
Incident ID: ____ Severity: ____ UTC start: ____ Owner: ____
Release: ____ Subscriptions: ____ Evidence: ____
Containment: ____ Recovery verification: ____ Approvals: ____
