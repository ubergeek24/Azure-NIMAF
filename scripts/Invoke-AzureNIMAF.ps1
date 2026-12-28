[CmdletBinding()]param(
 [ValidateSet('Validate','Discover')][string]$Mode='Validate',
 [string]$ConfigPath
)
$ErrorActionPreference='Stop'
$RepoRoot=Split-Path -Parent $PSScriptRoot
if(-not $ConfigPath){$ConfigPath=Join-Path $RepoRoot 'config/Phase0Settings.json'}
Import-Module (Join-Path $RepoRoot 'modules/Phase0.Common.psm1') -Force -ErrorAction Stop
$config=Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json -ErrorAction Stop
$out=Join-Path $RepoRoot $config.OutputDirectory
$results=@(Get-ChildItem (Join-Path $RepoRoot 'rbac') -Filter '*.json' | ForEach-Object { Test-NimafRoleDefinition -Path $_.FullName })
$subs=@(Get-NimafScope -Path (Join-Path $RepoRoot 'config/SubscriptionScope.csv'))
if($Mode -eq 'Validate'){
 Write-Host "Static validation complete. Included subscription entries: $($subs.Count). No Azure calls made."
 $results | Format-Table File,Passed,Issues -AutoSize
 if(@($results|Where-Object {-not $_.Passed}).Count){Write-Warning 'Role definitions have findings (including expected placeholders).'}
 return
}
if(@($results|Where-Object {-not $_.Passed}).Count){throw 'RBAC validation failed. Resolve findings before discovery.'}
if($config.ExpectedTenantId -match 'REPLACE_WITH'){throw 'Set ExpectedTenantId first.'}
if(-not (Get-Command az -ErrorAction SilentlyContinue)){throw 'Azure CLI not found.'}
$accountJson=& az account show --output json
if($LASTEXITCODE -ne 0){throw 'Azure CLI authentication failed.'}
$account=$accountJson|ConvertFrom-Json
if($account.tenantId -ne $config.ExpectedTenantId){throw 'Tenant mismatch. Aborting.'}
$actualJson=& az account list --all --output json
if($LASTEXITCODE -ne 0){throw 'Unable to enumerate subscriptions.'}
$actual=@($actualJson|ConvertFrom-Json)
$report=@(foreach($s in $subs){
 $found=@($actual|Where-Object {$_.id -eq $s.SubscriptionId})
 [pscustomobject]@{SubscriptionId=$s.SubscriptionId;Visible=($found.Count -gt 0);Status=$(if($found.Count){'Visible'}else{'NotVisibleOrUnauthorized'})}
})
New-Item -ItemType Directory -Force -Path $out | Out-Null
$results | Export-Csv (Join-Path $out 'RBACValidationReport.csv')
$report | Export-Csv (Join-Path $out 'SubscriptionCoverage.csv')
Write-Host 'Subscription visibility assessment completed. No resource changes performed.'
