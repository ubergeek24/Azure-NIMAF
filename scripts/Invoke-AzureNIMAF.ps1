[CmdletBinding()]param(
 [ValidateSet('Validate','Discover')][string]$Mode='Validate',
 [string]$ConfigPath=(Join-Path $PSScriptRoot 'config/Phase0Settings.json')
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'modules/Phase0.Common.psm1') -Force
$config=Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
$out=Join-Path $PSScriptRoot $config.OutputDirectory
New-Item -ItemType Directory -Force -Path $out | Out-Null
$results=@(Get-ChildItem (Join-Path $PSScriptRoot 'rbac') -Filter '*.json' | ForEach-Object { Test-NimafRoleDefinition $_.FullName })
$results | Export-Csv (Join-Path $out 'RBACValidationReport.csv') -NoTypeInformation
if(@($results | Where-Object {-not $_.Passed}).Count -gt 0){Write-Warning 'RBAC role validation failed; review report before deployment.'}
$subs=@(Get-NimafScope (Join-Path $PSScriptRoot 'config/SubscriptionScope.csv'))
if($Mode -eq 'Validate') { Write-Host "Static validation complete. Included subscription entries: $($subs.Count). No Azure calls made."; return }
if($config.ExpectedTenantId -match 'REPLACE_WITH'){throw 'Set ExpectedTenantId first.'}
if(-not (Get-Command az -ErrorAction SilentlyContinue)){throw 'Azure CLI not found.'}
$account=az account show --output json | ConvertFrom-Json
if($LASTEXITCODE -ne 0){throw 'Azure CLI authentication failed.'}
if($account.tenantId -ne $config.ExpectedTenantId){throw 'Tenant mismatch. Aborting.'}
$actual=@(az account list --all --output json | ConvertFrom-Json)
if($LASTEXITCODE -ne 0){throw 'Unable to enumerate subscriptions.'}
$report=foreach($s in $subs){
 $found=@($actual | Where-Object {$_.id -eq $s.SubscriptionId})
 [pscustomobject]@{SubscriptionId=$s.SubscriptionId;Visible=($found.Count -gt 0);Status=$(if($found.Count){'Visible'}else{'NotVisibleOrUnauthorized'})}
}
$report | Export-Csv (Join-Path $out 'SubscriptionCoverage.csv') -NoTypeInformation
Write-Host 'Subscription visibility assessment completed. No resource changes performed.'
