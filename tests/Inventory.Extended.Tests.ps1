BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../modules/Inventory.psm1') -Force
}
Describe 'Inventory export with mocked Resource Graph' {
    BeforeEach {
        $script:tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('nimaf-inv-' + [guid]::NewGuid().ToString('N'))
        New-Item -Path $script:tempRoot -ItemType Directory -Force | Out-Null
        $script:types = Join-Path $script:tempRoot 'types.json'
        @{ VirtualNetworks='microsoft.network/virtualnetworks'; NetworkSecurityGroups='microsoft.network/networksecuritygroups' } | ConvertTo-Json | Set-Content $script:types
        $script:out = Join-Path $script:tempRoot 'out'
        $script:resources = @(
            [pscustomobject]@{id='/subscriptions/s1/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/v1';name='v1';type='microsoft.network/virtualnetworks';subscriptionId='s1';resourceGroup='rg';location='eastus';tags=@{};properties=@{addressSpace=@{addressPrefixes=@('10.0.0.0/16')}}},
            [pscustomobject]@{id='/subscriptions/s1/resourceGroups/rg/providers/Microsoft.Network/networkSecurityGroups/n1';name='n1';type='microsoft.network/networksecuritygroups';subscriptionId='s1';resourceGroup='rg';location='westus2';tags=@{};properties=@{securityRules=@()}}
        )
    }
    AfterEach { Remove-Item -LiteralPath $script:tempRoot -Recurse -Force }
    It 'Exports matching category and empty category with headers' {
        Mock -ModuleName Inventory Get-NimafGraphResources { return $script:resources }
        $summary = @(Export-NimafInventory -SubscriptionId 's1' -OutputDirectory $script:out -TypesFile $script:types -Regions @('eastus'))
        ($summary | Where-Object Category -eq 'VirtualNetworks').Count | Should -Be 1
        ($summary | Where-Object Category -eq 'NetworkSecurityGroups').Count | Should -Be 0
        @(Import-Csv (Join-Path $script:out 'VirtualNetworks.csv')).Count | Should -Be 1
        @(Import-Csv (Join-Path $script:out 'NetworkSecurityGroups.csv')).Count | Should -Be 0
        @(Import-Csv (Join-Path $script:out 'InventoryCoverage.csv')).Count | Should -Be 2
    }
    It 'Keeps global resources even with a region filter' {
        $script:resources[1].location = 'global'
        Mock -ModuleName Inventory Get-NimafGraphResources { return $script:resources }
        $null = Export-NimafInventory -SubscriptionId 's1' -OutputDirectory $script:out -TypesFile $script:types -Regions @('eastus')
        @(Import-Csv (Join-Path $script:out 'NetworkSecurityGroups.csv')).Count | Should -Be 1
    }
    It 'Exports all regions when no region filter is supplied' {
        Mock -ModuleName Inventory Get-NimafGraphResources { return $script:resources }
        $null = Export-NimafInventory -SubscriptionId 's1' -OutputDirectory $script:out -TypesFile $script:types
        @(Import-Csv (Join-Path $script:out 'NetworkSecurityGroups.csv')).Count | Should -Be 1
    }
    It 'Preserves nested properties in JSON export' {
        Mock -ModuleName Inventory Get-NimafGraphResources { return $script:resources }
        $null = Export-NimafInventory -SubscriptionId 's1' -OutputDirectory $script:out -TypesFile $script:types
        $raw = @(Get-Content (Join-Path $script:out 'RawResourceGraph.json') -Raw | ConvertFrom-Json -Depth 100)
        $raw.Count | Should -Be 2
        $raw[0].properties.addressSpace.addressPrefixes[0] | Should -Be '10.0.0.0/16'
    }
    It 'Propagates collector failures without writing success coverage' {
        Mock -ModuleName Inventory Get-NimafGraphResources { throw 'AuthorizationFailed' }
        { Export-NimafInventory -SubscriptionId 's1' -OutputDirectory $script:out -TypesFile $script:types } | Should -Throw '*AuthorizationFailed*'
        (Test-Path (Join-Path $script:out 'InventoryCoverage.csv')) | Should -BeFalse
    }
}
Describe 'Resource Graph pagination boundaries' {
    It 'Uses successive skip offsets and stops on short page' {
        Mock -ModuleName Inventory Invoke-NimafCli {
            param($Arguments)
            $skip = $Arguments[[array]::IndexOf($Arguments,'--skip') + 1]
            if ($skip -eq '0') { return [pscustomobject]@{data=@([pscustomobject]@{id='a'},[pscustomobject]@{id='b'})} }
            if ($skip -eq '2') { return [pscustomobject]@{data=@([pscustomobject]@{id='c'})} }
            throw "Unexpected skip: $skip"
        }
        $rows = @(Get-NimafGraphResources -SubscriptionId 's1' -PageSize 2)
        $rows.Count | Should -Be 3
        Should -Invoke Invoke-NimafCli -ModuleName Inventory -Exactly -Times 2
    }
    It 'Rejects an invalid CLI response without a data property' {
        Mock -ModuleName Inventory Invoke-NimafCli { return [pscustomobject]@{unexpected='value'} }
        { Get-NimafGraphResources -SubscriptionId 's1' -PageSize 2 } | Should -Throw
    }
}
