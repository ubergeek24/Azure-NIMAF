# Azure-NIMAF production deployment checklist

## Governance and scope
- [ ] Identify business owner, technical owner, and security approver.
- [ ] Approve tenant and management-group boundaries and subscription allowlist.
- [ ] Confirm regional filters and expected inventory coverage.
- [ ] Record exceptions and data retention requirements.

## Identity and least privilege
- [ ] Use dedicated identity with reviewed inventory-reader role.
- [ ] Replace all tenant, subscription, and management-group placeholders.
- [ ] Confirm role operations against current Azure provider catalog.
- [ ] Review inherited assignments, deny assignments, and effective permissions.
- [ ] Keep diagnostic actions and storage/Log Analytics access separately approved.
- [ ] Do not store Azure credentials in GitHub repository or workflow files.

## Quality gates
- [ ] CI passes on Ubuntu and Windows PowerShell 7.
- [ ] Mock pagination, empty response, access denial, and malformed data cases pass.
- [ ] Pester test reports are archived and reviewed.
- [ ] Run live read-only integration checks in approved test subscription.
- [ ] Verify missing/failed scopes never count as zero resources.
- [ ] Confirm reconciliation confidence is not labeled absolute completeness.
- [ ] Validate sample reports, schema versions, and UTC timestamps.
- [ ] Review dashboard accessibility and print-to-PDF manually.

## Operational readiness
- [ ] Configure least-privilege runner or approved operator workstation.
- [ ] Confirm output location, encryption, and retention.
- [ ] Establish execution schedule, alerting, and escalation owner.
- [ ] Document rollback: disable schedule, revoke assignment if needed, preserve logs.
- [ ] Approve change ticket and sign-off before production discovery.
- [ ] Conduct first run with restricted subscription scope.
- [ ] Compare collected subscription list with authoritative inventory.
- [ ] Expand scope only after acceptance evidence is recorded.

## Release gate
- [ ] Security approval: __________
- [ ] Operations approval: ________
- [ ] Test evidence: _____________
- [ ] Release version: ___________
- [ ] Approval date (UTC): _______
