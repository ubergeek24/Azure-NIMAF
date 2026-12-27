Set-StrictMode -Version Latest
function Export-NimafRemediation {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$InventoryRun,[Parameter(Mandatory)][string]$OutputDirectory)
 New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
 $items=[System.Collections.Generic.List[object]]::new()
 $coverage=Join-Path $InventoryRun 'CombinedCoverage.csv'
 if(Test-Path $coverage){foreach($r in @(Import-Csv $coverage | Where-Object {$_.Status -ne 'GraphQuerySucceeded'})){
  $items.Add([pscustomobject]@{FindingId="COLLECT-$($r.SubscriptionId)";SubscriptionId=$r.SubscriptionId;Category=$r.Category;Priority='Critical';Finding='Collection failed or incomplete';Recommendation='Verify tenant scope, identity RBAC, and retry discovery; do not infer missing resources';Evidence=$r.Status;Validation='Repeat collection and confirm success';Owner='Unassigned';DueDate='';Status='Proposed';AutoRemediate='No'})
 }}
 $confidence=Join-Path $InventoryRun 'ReconciliationConfidence.csv'
 if(Test-Path $confidence){foreach($r in @(Import-Csv $confidence | Where-Object {$_.Confidence -ne 'High'})){
  $priority=if($r.Confidence -eq 'Unknown'){'High'}else{'Medium'}
  $items.Add([pscustomobject]@{FindingId="RECON-$($r.SubscriptionId)-$($r.Category)";SubscriptionId=$r.SubscriptionId;Category=$r.Category;Priority=$priority;Finding="Reconciliation confidence: $($r.Confidence)";Recommendation='Review ARG-only and service-only IDs; validate service API permissions and child resource completeness';Evidence="Matched=$($r.Matched); ARGOnly=$($r.ARGOnly); ServiceOnly=$($r.ServiceOnly); Failures=$($r.Failures)";Validation='Re-run reconciliation with approved read-only identity';Owner='Unassigned';DueDate='';Status='Proposed';AutoRemediate='No'})
 }}
 $changes=Join-Path $InventoryRun 'ResourceChanges.csv'
 if(Test-Path $changes){foreach($r in @(Import-Csv $changes | Where-Object {$_.Change -eq 'MissingInCurrentObservation'})){
  $items.Add([pscustomobject]@{FindingId="TREND-$([guid]::NewGuid().ToString('N').Substring(0,8))";SubscriptionId=$r.SubscriptionId;Category=$r.Type;Priority='High';Finding='Resource missing from current observation';Recommendation='Confirm resource state in Azure and inspect collection logs before treating as deletion';Evidence=$r.ResourceId;Validation='Read resource by ID and compare snapshots';Owner='Unassigned';DueDate='';Status='Proposed';AutoRemediate='No'})
 }}
 $path=Join-Path $OutputDirectory 'RemediationRecommendations.csv'
 if($items.Count){$items | Export-Csv $path -NoTypeInformation}else{'FindingId,SubscriptionId,Category,Priority,Finding,Recommendation,Evidence,Validation,Owner,DueDate,Status,AutoRemediate' | Set-Content $path}
 return $path
}
Export-ModuleMember -Function Export-NimafRemediation
