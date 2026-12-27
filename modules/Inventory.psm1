Set-StrictMode -Version Latest
function Invoke-NimafCli {
 [CmdletBinding()]param([Parameter(Mandatory)][string[]]$Arguments)
 $output=& az @Arguments 2>&1
 if($LASTEXITCODE -ne 0){throw "az $($Arguments -join ' ') failed: $(($output|Out-String).Trim())"}
 $text=($output|Out-String).Trim()
 if(-not $text){throw 'Empty CLI response'}
 return ($text|ConvertFrom-Json -Depth 100)
}
function Get-NimafGraphResources {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$SubscriptionId,[int]$PageSize=500)
 $query='Resources | project id, name, type, subscriptionId, resourceGroup, location, tags, properties | order by id asc'
 $all=[System.Collections.Generic.List[object]]::new();$seen=[System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase);$skip=0
 do {
  $response=Invoke-NimafCli -Arguments @('graph','query','-q',$query,'--subscriptions',$SubscriptionId,'--first',"$PageSize",'--skip',"$skip",'--output','json','--only-show-errors')
  $batch=@($response.data | Where-Object {$_})
  foreach($r in $batch){if($r.id -and $seen.Add([string]$r.id)){$all.Add($r)}}
  $skip+=$batch.Count
  if($skip -ge 200000){throw 'Pagination safety limit exceeded'}
 }while($batch.Count -eq $PageSize)
 return $all.ToArray()
}
function Export-NimafInventory {
 [CmdletBinding()]param([string]$SubscriptionId,[string]$OutputDirectory,[string]$TypesFile,[string[]]$Regions=@())
 New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
 $types=Get-Content $TypesFile -Raw|ConvertFrom-Json
 $all=@(Get-NimafGraphResources -SubscriptionId $SubscriptionId)
 if($Regions.Count){$all=@($all|Where-Object {$_.location -in $Regions -or $_.location -eq 'global' -or -not $_.location})}
 $all|ConvertTo-Json -Depth 100|Set-Content (Join-Path $OutputDirectory 'RawResourceGraph.json')
 $summary=@(foreach($type in $types.PSObject.Properties){
  $rows=@($all|Where-Object {$_.type -ieq $type.Value})
  $flat=@(foreach($r in $rows){[pscustomobject]@{ResourceId=$r.id;Name=$r.name;SubscriptionId=$SubscriptionId;ResourceGroup=$r.resourceGroup;Region=$r.location;Type=$r.type;PropertiesJson=($r.properties|ConvertTo-Json -Depth 100 -Compress)}})
  $path=Join-Path $OutputDirectory "$($type.Name).csv"
  if($flat.Count){$flat|Export-Csv $path -NoTypeInformation}else{'ResourceId,Name,SubscriptionId,ResourceGroup,Region,Type,PropertiesJson'|Set-Content $path}
  [pscustomobject]@{SubscriptionId=$SubscriptionId;Category=$type.Name;ResourceType=$type.Value;Count=$rows.Count;Status='GraphQuerySucceeded';Note='ARG observation only; child resource reconciliation may be needed'}
 })
 $summary|Export-Csv (Join-Path $OutputDirectory 'InventoryCoverage.csv') -NoTypeInformation
 return $summary
}
Export-ModuleMember -Function Invoke-NimafCli,Get-NimafGraphResources,Export-NimafInventory
