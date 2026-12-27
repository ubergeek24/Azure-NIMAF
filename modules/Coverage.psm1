function Get-NimafConfidence {
 param([int]$Matched,[int]$ArgOnly,[int]$ServiceOnly,[int]$NotVerified,[int]$Failures)
 $total=$Matched+$ArgOnly+$ServiceOnly+$NotVerified
 if($Failures -gt 0 -or $NotVerified -gt 0 -or $total -eq 0){return [pscustomobject]@{Confidence='Unknown';MatchRate=''}}
 $rate=[math]::Round(100*$Matched/$total,1)
 [pscustomobject]@{Confidence=$(if($rate -ge 98){'High'}elseif($rate -ge 90){'Moderate'}else{'Low'});MatchRate=$rate}
}
function Export-NimafCombinedCoverage {
 param([string]$InventoryRun)
 $all=@(foreach($folder in @(Get-ChildItem $InventoryRun -Directory)){$file=Join-Path $folder.FullName 'InventoryCoverage.csv';if(Test-Path $file){Import-Csv $file}})
 $statuses=Join-Path $InventoryRun 'SubscriptionCollectionStatus.csv'
 if(Test-Path $statuses){$all+=@(Import-Csv $statuses|Where-Object {$_.Status -ne 'GraphQuerySucceeded'}|ForEach-Object {[pscustomobject]@{SubscriptionId=$_.SubscriptionId;Category='SubscriptionCollection';ResourceType='';Count=0;Status=$_.Status;Note=$_.Details}})}
 if($all.Count){$all|Export-Csv (Join-Path $InventoryRun 'CombinedCoverage.csv') -NoTypeInformation}else{'SubscriptionId,Category,ResourceType,Count,Status,Note'|Set-Content (Join-Path $InventoryRun 'CombinedCoverage.csv')}
 $confidence=@(foreach($folder in @(Get-ChildItem $InventoryRun -Directory)){foreach($kind in @('subnet','peering')){
  $file=Join-Path $folder.FullName "reconciliation/$kind-Comparison.csv";$obs=Join-Path $folder.FullName 'reconciliation/ServiceAPIObservations.csv'
  $rows=if(Test-Path $file){@(Import-Csv $file)}else{@()};$failed=if(Test-Path $obs){@((Import-Csv $obs)|Where-Object {$_.Kind -eq $kind -and $_.Status -eq 'CollectionFailed'}).Count}else{0}
  $m=@($rows|Where-Object Status -eq 'Matched').Count;$a=@($rows|Where-Object Status -eq 'ARGOnly').Count;$s=@($rows|Where-Object Status -eq 'ServiceOnly').Count;$n=@($rows|Where-Object Status -eq 'NotVerified').Count
  $c=Get-NimafConfidence -Matched $m -ArgOnly $a -ServiceOnly $s -NotVerified $n -Failures $failed
  [pscustomobject]@{SubscriptionId=$folder.Name;Category=$kind;Matched=$m;ARGOnly=$a;ServiceOnly=$s;NotVerified=$n;Failures=$failed;MatchRate=$c.MatchRate;Confidence=$c.Confidence}
 }})
 if($confidence.Count){$confidence|Export-Csv (Join-Path $InventoryRun 'ReconciliationConfidence.csv') -NoTypeInformation}else{'SubscriptionId,Category,Matched,ARGOnly,ServiceOnly,NotVerified,Failures,MatchRate,Confidence'|Set-Content (Join-Path $InventoryRun 'ReconciliationConfidence.csv')}
 return $all
}
Export-ModuleMember -Function Get-NimafConfidence,Export-NimafCombinedCoverage
