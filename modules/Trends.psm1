Set-StrictMode -Version Latest
function Compare-NimafRuns {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$PreviousRun,[Parameter(Mandatory)][string]$CurrentRun,[Parameter(Mandatory)][string]$OutputDirectory)
 New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
 <#
 **$old=Import-Csv (Join-Path $PreviousRun 'CombinedCoverage.csv');$new=Import-Csv (Join-Path $CurrentRun 'CombinedCoverage.csv')
 **$keys=@($old+$new | ForEach-Object {"$($_.SubscriptionId)|$($_.Category)"} | Sort-Object -Unique)
 #>
$old = @(Import-Csv (Join-Path $PreviousRun 'CombinedCoverage.csv'))
$new = @(Import-Csv (Join-Path $CurrentRun 'CombinedCoverage.csv'))

$combined = @($old) + @($new)

$keys = @(
    $combined |
        ForEach-Object {
            "$($_.SubscriptionId)|$($_.Category)"
        } |
        Sort-Object -Unique
)
 $trends=@(foreach($key in $keys){
  $a=@($old | Where-Object {"$($_.SubscriptionId)|$($_.Category)" -eq $key}) | Select-Object -First 1
  $b=@($new | Where-Object {"$($_.SubscriptionId)|$($_.Category)" -eq $key}) | Select-Object -First 1
  $valid=($a -and $b -and $a.Status -eq 'GraphQuerySucceeded' -and $b.Status -eq 'GraphQuerySucceeded')
  [pscustomobject]@{SubscriptionId=($key -split '\|')[0];Category=($key -split '\|')[1];PreviousCount=$(if($a){$a.Count}else{''});CurrentCount=$(if($b){$b.Count}else{''});Delta=$(if($valid){[int]$b.Count-[int]$a.Count}else{''});Status=$(if($valid){'Comparable'}else{'NotComparable'});Reason=$(if($valid){'Both queries succeeded; counts are observations'}else{'Missing or failed scope in at least one run'})}
 })
 $trends | Export-Csv (Join-Path $OutputDirectory 'InventoryTrends.csv') -NoTypeInformation
 $changes=[System.Collections.Generic.List[object]]::new()
 $oldStatus=@{};foreach($x in $old){$oldStatus["$($x.SubscriptionId)|$($x.Category)"]=$x.Status}
 $newStatus=@{};foreach($x in $new){$newStatus["$($x.SubscriptionId)|$($x.Category)"]=$x.Status}
 $subs=@(Get-ChildItem $PreviousRun -Directory | Select-Object -ExpandProperty Name)+@(Get-ChildItem $CurrentRun -Directory | Select-Object -ExpandProperty Name) | Sort-Object -Unique
 foreach($sub in $subs){
  $oldFile=Join-Path $PreviousRun "$sub/RawResourceGraph.json";$newFile=Join-Path $CurrentRun "$sub/RawResourceGraph.json"
  if(-not (Test-Path $oldFile) -or -not (Test-Path $newFile)){continue}
  $before=@(Get-Content $oldFile -Raw | ConvertFrom-Json -Depth 100);$after=@(Get-Content $newFile -Raw | ConvertFrom-Json -Depth 100)
  $left=@{};foreach($r in $before){if($r.id){$left[$r.id.ToLowerInvariant()]=$r}}
  $right=@{};foreach($r in $after){if($r.id){$right[$r.id.ToLowerInvariant()]=$r}}
  foreach($id in @($left.Keys+$right.Keys | Sort-Object -Unique)){
   $a=$left[$id];$b=$right[$id]
   $category=if($b){$b.type}else{$a.type}
   $isComparable=($oldStatus["$sub|$category"] -eq 'GraphQuerySucceeded' -and $newStatus["$sub|$category"] -eq 'GraphQuerySucceeded')
   # Category keys in coverage are friendly names, so require run-wide successful status instead.
   $runStatusOld=Join-Path $PreviousRun 'SubscriptionCollectionStatus.csv';$runStatusNew=Join-Path $CurrentRun 'SubscriptionCollectionStatus.csv'
   $okOld=(Test-Path $runStatusOld) -and @((Import-Csv $runStatusOld) | Where-Object {$_.SubscriptionId -eq $sub -and $_.Status -eq 'GraphQuerySucceeded'}).Count -gt 0
   $okNew=(Test-Path $runStatusNew) -and @((Import-Csv $runStatusNew) | Where-Object {$_.SubscriptionId -eq $sub -and $_.Status -eq 'GraphQuerySucceeded'}).Count -gt 0
   if(-not ($okOld -and $okNew)){$state='NotVerified'}elseif(-not $a){$state='AddedObserved'}elseif(-not $b){$state='MissingInCurrentObservation'}else{
    $pa=($a.properties | ConvertTo-Json -Depth 100 -Compress);$pb=($b.properties | ConvertTo-Json -Depth 100 -Compress)
    $state=if($pa -ceq $pb){'UnchangedObserved'}else{'PropertiesChangedObserved'}
   }
   if($state -ne 'UnchangedObserved'){$changes.Add([pscustomobject]@{SubscriptionId=$sub;ResourceId=$id;Type=$category;Change=$state;Note='Observed snapshot difference; verify before remediation'})}
  }
 }
 if($changes.Count){$changes | Export-Csv (Join-Path $OutputDirectory 'ResourceChanges.csv') -NoTypeInformation}else{'SubscriptionId,ResourceId,Type,Change,Note' | Set-Content (Join-Path $OutputDirectory 'ResourceChanges.csv')}
 return $trends
}
Export-ModuleMember -Function Compare-NimafRuns
