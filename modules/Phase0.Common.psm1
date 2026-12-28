Set-StrictMode -Version Latest
function Test-NimafRoleDefinition {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $issues=[System.Collections.Generic.List[string]]::new()
 try {
  $role=Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
  foreach($field in @('Name','IsCustom','Description','Actions','NotActions','AssignableScopes')){
   if($field -notin $role.PSObject.Properties.Name){$issues.Add("Missing $field")}
  }
  if($role.IsCustom -ne $true){$issues.Add('IsCustom must be true')}
  if(-not $role.Name){$issues.Add('Role name is empty')}
  if(-not @($role.Actions).Count){$issues.Add('Actions are empty')}
  if(-not @($role.AssignableScopes).Count){$issues.Add('AssignableScopes are empty')}
  if((@($role.AssignableScopes) -join ',') -match 'REPLACE_WITH'){$issues.Add('Unresolved assignable scope placeholder')}
  foreach($action in @($role.Actions)){
   if($action -eq '*' -or $action -match '/(write|delete)$' -or $action -match '^Microsoft\.Authorization/\*$'){$issues.Add("Potentially privileged action: $action")}
  }
  if(@($role.DataActions).Count -gt 0){$issues.Add('DataActions require separate security review')}
 }catch{$issues.Add("Unable to parse role: $($_.Exception.Message)")}
 [pscustomobject]@{File=$Path;Passed=($issues.Count -eq 0);Issues=($issues -join '; ')}
}
function Get-NimafScope {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $rows=@(Import-Csv -LiteralPath $Path -ErrorAction Stop)
 $seen=[System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
 $included=[System.Collections.Generic.List[object]]::new()
 foreach($row in $rows){
  if($null -eq $row.SubscriptionId -or $null -eq $row.Include){throw 'Scope CSV requires SubscriptionId and Include columns'}
  $guid=[guid]::Empty
  if(-not [guid]::TryParse($row.SubscriptionId,[ref]$guid) -or $guid -eq [guid]::Empty){throw "Invalid subscription GUID: $($row.SubscriptionId)"}
  if($row.Include -notin @('true','false')){throw "Invalid Include value: $($row.Include)"}
  if(-not $seen.Add($guid.ToString())){throw "Duplicate subscription: $guid"}
  if($row.Include -eq 'true'){$included.Add([pscustomobject]@{SubscriptionId=$guid.ToString();Include=$true})}
 }
 return $included.ToArray()
}
Export-ModuleMember -Function Test-NimafRoleDefinition,Get-NimafScope
