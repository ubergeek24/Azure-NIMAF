function Compare-NimafChildren {
 [CmdletBinding()]param([string]$NormalizedCsv,[string]$ServiceCsv,[ValidateSet('subnet','peering')][string]$Kind,[string]$OutputCsv)
 $expected=@(Import-Csv $NormalizedCsv|Where-Object {$_.ResourceId});$observations=@(Import-Csv $ServiceCsv|Where-Object {$_.Kind -eq $Kind})
 $actual=@($observations|Where-Object {$_.Status -eq 'ServiceAPIObserved'});$failed=@($observations|Where-Object {$_.Status -eq 'CollectionFailed'})
 $lookup=@{};foreach($r in $actual){$lookup[$r.ResourceId.ToLowerInvariant()]=$true}
 $exp=@{};foreach($r in $expected){$exp[$r.ResourceId.ToLowerInvariant()]=$true}
 $rows=@(foreach($r in $expected){[pscustomobject]@{Kind=$Kind;ResourceId=$r.ResourceId;Status=$(if($lookup.ContainsKey($r.ResourceId.ToLowerInvariant())){'Matched'}elseif(@($failed|Where-Object {$_.VNetId -eq $r.VNetId}).Count){'NotVerified'}else{'ARGOnly'})}})
 $rows+=@(foreach($r in $actual){if(-not $exp.ContainsKey($r.ResourceId.ToLowerInvariant())){[pscustomobject]@{Kind=$Kind;ResourceId=$r.ResourceId;Status='ServiceOnly'}}})
 if($rows.Count){$rows|Export-Csv $OutputCsv -NoTypeInformation}else{'Kind,ResourceId,Status'|Set-Content $OutputCsv}
 return $rows
}
function Invoke-NimafReconciliation {
 [CmdletBinding()]param([string]$VNetCsv,[string]$OutputDirectory)
 New-Item -ItemType Directory -Force -Path $OutputDirectory|Out-Null
 $rows=@(foreach($v in @(Import-Csv $VNetCsv|Where-Object {$_.ResourceId})){
  if($v.ResourceId -notmatch '^/subscriptions/([^/]+)/resourceGroups/([^/]+)/providers/Microsoft.Network/virtualNetworks/([^/]+)$'){continue}
  $sub=$Matches[1];$rg=$Matches[2];$name=$Matches[3]
  foreach($kind in @('subnet','peering')){
   $output=& az network vnet $kind list --subscription $sub --resource-group $rg --vnet-name $name --output json --only-show-errors 2>&1
   if($LASTEXITCODE -ne 0){[pscustomobject]@{VNetId=$v.ResourceId;Kind=$kind;ResourceId='';Status='CollectionFailed';Detail=($output|Out-String).Trim()};continue}
   foreach($item in @(($output|Out-String|ConvertFrom-Json -Depth 100))){[pscustomobject]@{VNetId=$v.ResourceId;Kind=$kind;ResourceId=$item.id;Status='ServiceAPIObserved';Detail=$item.name}}
  }
 })
 if($rows.Count){$rows|Export-Csv (Join-Path $OutputDirectory 'ServiceAPIObservations.csv') -NoTypeInformation}else{'VNetId,Kind,ResourceId,Status,Detail'|Set-Content (Join-Path $OutputDirectory 'ServiceAPIObservations.csv')}
 return $rows
}
Export-ModuleMember -Function Compare-NimafChildren,Invoke-NimafReconciliation
