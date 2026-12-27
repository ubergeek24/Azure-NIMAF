BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../modules/Reconcile.psm1') -Force
    $script:module = Get-Module Reconcile
    # Install a function named az in the module session state. No external az process is launched.
    & $script:module {
        Set-Item -Path Function:script:az -Value {
            $argsList = @($args)
            $kind = [string]$argsList[2]
            $global:NimafCliCalls.Add($kind) | Out-Null
            if ($global:NimafFailKind -eq $kind) {
                $global:LASTEXITCODE = 1
                return 'AuthorizationFailed'
            }
            $global:LASTEXITCODE = 0
            if ($global:NimafEmptyKind -eq $kind) { return '[]' }
            $vnetName = [string]$argsList[[array]::IndexOf($argsList, '--vnet-name') + 1]
            return (@([pscustomobject]@{
                id = "/subscriptions/s1/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/$vnetName/$kind/entry1"
                name = 'entry1'
            }) | ConvertTo-Json -Compress -Depth 10 -AsArray)
        }
    }
}

Describe 'Invoke-NimafReconciliation mocked CLI boundary' {
    BeforeEach {
        $script:tempDir = Join-Path ([IO.Path]::GetTempPath()) ('nimaf-cli-' + [guid]::NewGuid().ToString('N'))
        New-Item -Path $script:tempDir -ItemType Directory | Out-Null
        $script:vnetCsv = Join-Path $script:tempDir 'vnets.csv'
        $script:outputDir = Join-Path $script:tempDir 'output'
        $global:NimafCliCalls = [System.Collections.Generic.List[string]]::new()
        $global:NimafFailKind = ''
        $global:NimafEmptyKind = ''
        $global:LASTEXITCODE = 0
        $script:validId = '/subscriptions/s1/resourceGroups/rg/providers/Microsoft.Network/virtualNetworks/v1'
    }
    AfterEach {
        Remove-Item -LiteralPath $script:tempDir -Recurse -Force
        Remove-Variable NimafCliCalls,NimafFailKind,NimafEmptyKind -Scope Global -ErrorAction SilentlyContinue
    }
    It 'Collects subnet and peering observations and exports CSV' {
        [pscustomobject]@{ResourceId=$script:validId} | Export-Csv $script:vnetCsv -NoTypeInformation
        $rows = @(Invoke-NimafReconciliation -VNetCsv $script:vnetCsv -OutputDirectory $script:outputDir)
        $rows.Count | Should -Be 2
        @($rows | Where-Object Status -eq 'ServiceAPIObserved').Count | Should -Be 2
        $global:NimafCliCalls.Count | Should -Be 2
        @(Import-Csv (Join-Path $script:outputDir 'ServiceAPIObservations.csv')).Count | Should -Be 2
    }
    It 'Records a subnet failure but continues peering collection' {
        [pscustomobject]@{ResourceId=$script:validId} | Export-Csv $script:vnetCsv -NoTypeInformation
        $global:NimafFailKind = 'subnet'
        $rows = @(Invoke-NimafReconciliation -VNetCsv $script:vnetCsv -OutputDirectory $script:outputDir)
        ($rows | Where-Object Kind -eq 'subnet').Status | Should -Be 'CollectionFailed'
        ($rows | Where-Object Kind -eq 'peering').Status | Should -Be 'ServiceAPIObserved'
        $global:NimafCliCalls.Count | Should -Be 2
    }
    It 'Handles successful empty service API responses' {
        [pscustomobject]@{ResourceId=$script:validId} | Export-Csv $script:vnetCsv -NoTypeInformation
        $global:NimafEmptyKind = 'subnet'
        $rows = @(Invoke-NimafReconciliation -VNetCsv $script:vnetCsv -OutputDirectory $script:outputDir)
        @($rows | Where-Object Kind -eq 'subnet').Count | Should -Be 0
        @($rows | Where-Object Kind -eq 'peering').Count | Should -Be 1
    }
    It 'Skips malformed VNet IDs without invoking CLI' {
        [pscustomobject]@{ResourceId='invalid-id'} | Export-Csv $script:vnetCsv -NoTypeInformation
        $rows = @(Invoke-NimafReconciliation -VNetCsv $script:vnetCsv -OutputDirectory $script:outputDir)
        $rows.Count | Should -Be 0
        $global:NimafCliCalls.Count | Should -Be 0
        (Get-Content (Join-Path $script:outputDir 'ServiceAPIObservations.csv') -Raw).Trim() | Should -Be 'VNetId,Kind,ResourceId,Status,Detail'
    }
    It 'Collects both kinds for multiple VNets' {
        @(
            [pscustomobject]@{ResourceId=$script:validId},
            [pscustomobject]@{ResourceId=$script:validId.Replace('/v1','/v2')}
        ) | Export-Csv $script:vnetCsv -NoTypeInformation
        $rows = @(Invoke-NimafReconciliation -VNetCsv $script:vnetCsv -OutputDirectory $script:outputDir)
        $rows.Count | Should -Be 4
        $global:NimafCliCalls.Count | Should -Be 4
    }
}
