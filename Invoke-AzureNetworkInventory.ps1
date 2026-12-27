[CmdletBinding()]param([string]$ConfigPath=(Join-Path $PSScriptRoot 'config/Phase0Settings.json'))
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'modules/Inventory.psm1') -Force
$config=Get-Content $ConfigPath -Raw|ConvertFrom-Json
if($config.ExpectedTenantId -match 'REPLACE_WITH'){throw 'Configure ExpectedTenantId'}
$account=Invoke-NimafCli -Arguments @('account','show','--output','json')
if($account.tenantId -ne $config.ExpectedTenantId){throw 'Tenant mismatch'}
$visible=@(Invoke-NimafCli -Arguments @('account','list','--all','--output','json'))
$scope=@(Import-Csv (Join-Path $PSScriptRoot 'config/SubscriptionScope.csv')|Where-Object {$_.Include -match '^(?i:true|1|yes)$'})
$regions=@(Import-Csv (Join-Path $PSScriptRoot 'config/RegionScope.csv')|Where-Object {$_.Include -match '^(?i:true|1|yes)$'}|ForEach-Object {$_.Region})
$run=Join-Path $PSScriptRoot ('output/inventory-'+[datetime]::UtcNow.ToString('yyyyMMddTHHmmssZ'))
New-Item -ItemType Directory -Force -Path $run|Out-Null
$statuses=@(foreach($s in $scope){
 $id=$s.SubscriptionId
 if($id -notin @($visible|ForEach-Object {$_.id})){[pscustomobject]@{SubscriptionId=$id;Status='NotVisible';Details='Not authorized or not listed'};continue}
 try{$null=Export-NimafInventory -SubscriptionId $id -OutputDirectory (Join-Path $run $id) -TypesFile (Join-Path $PSScriptRoot 'config/InventoryTypes.json') -Regions $regions;[pscustomobject]@{SubscriptionId=$id;Status='GraphQuerySucceeded';Details='ARG observations collected'}}catch{[pscustomobject]@{SubscriptionId=$id;Status='Failed';Details=$_.Exception.Message}}
})
$statuses|Export-Csv (Join-Path $run 'SubscriptionCollectionStatus.csv') -NoTypeInformation
Write-Host "Inventory run: $run"
