BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../modules/Coverage.psm1') -Force
}

Describe 'Get-NimafConfidence boundaries' {
    It 'Returns Unknown for no observations' {
        $r = Get-NimafConfidence -Matched 0 -ArgOnly 0 -ServiceOnly 0 -NotVerified 0 -Failures 0
        $r.Confidence | Should -Be 'Unknown'
        $r.MatchRate | Should -Be ''
    }
    It 'Returns Unknown for collection failures even with matches' {
        $r = Get-NimafConfidence -Matched 100 -ArgOnly 0 -ServiceOnly 0 -NotVerified 0 -Failures 1
        $r.Confidence | Should -Be 'Unknown'
    }
    It 'Returns Unknown for unverified observations' {
        $r = Get-NimafConfidence -Matched 10 -ArgOnly 0 -ServiceOnly 0 -NotVerified 1 -Failures 0
        $r.Confidence | Should -Be 'Unknown'
    }
    It 'Classifies 98 percent as High' {
        $r = Get-NimafConfidence -Matched 98 -ArgOnly 1 -ServiceOnly 1 -NotVerified 0 -Failures 0
        $r.Confidence | Should -Be 'High'
        $r.MatchRate | Should -Be 98
    }
    It 'Classifies 97 percent as Moderate' {
        (Get-NimafConfidence -Matched 97 -ArgOnly 3 -ServiceOnly 0 -NotVerified 0 -Failures 0).Confidence | Should -Be 'Moderate'
    }
    It 'Classifies 90 percent as Moderate' {
        (Get-NimafConfidence -Matched 90 -ArgOnly 10 -ServiceOnly 0 -NotVerified 0 -Failures 0).Confidence | Should -Be 'Moderate'
    }
    It 'Classifies 89 percent as Low' {
        (Get-NimafConfidence -Matched 89 -ArgOnly 10 -ServiceOnly 1 -NotVerified 0 -Failures 0).Confidence | Should -Be 'Low'
    }
    It 'Classifies zero matches with observations as Low' {
        (Get-NimafConfidence -Matched 0 -ArgOnly 2 -ServiceOnly 1 -NotVerified 0 -Failures 0).Confidence | Should -Be 'Low'
    }
}

Describe 'Export-NimafCombinedCoverage offline integration' {
    BeforeEach {
        $script:run = Join-Path ([IO.Path]::GetTempPath()) ('nimaf-coverage-' + [guid]::NewGuid().ToString('N'))
        New-Item -Path $script:run -ItemType Directory -Force | Out-Null
    }
    AfterEach {
        if (Test-Path -LiteralPath $script:run) { Remove-Item -LiteralPath $script:run -Recurse -Force }
    }
    It 'Writes header-only reports for an empty inventory run' {
        $null = Export-NimafCombinedCoverage -InventoryRun $script:run
        (Test-Path (Join-Path $script:run 'CombinedCoverage.csv')) | Should -BeTrue
        (Test-Path (Join-Path $script:run 'ReconciliationConfidence.csv')) | Should -BeTrue
        @(Import-Csv (Join-Path $script:run 'CombinedCoverage.csv')).Count | Should -Be 0
    }
    It 'Aggregates coverage across subscriptions and retains collection failures' {
        foreach ($id in @('sub-a','sub-b')) {
            $folder = Join-Path $script:run $id
            New-Item -Path $folder -ItemType Directory | Out-Null
            [pscustomobject]@{SubscriptionId=$id;Category='VirtualNetworks';ResourceType='microsoft.network/virtualnetworks';Count=2;Status='GraphQuerySucceeded';Note=''} |
                Export-Csv (Join-Path $folder 'InventoryCoverage.csv') -NoTypeInformation
        }
        @(
            [pscustomobject]@{SubscriptionId='sub-a';Status='GraphQuerySucceeded';Details='OK'},
            [pscustomobject]@{SubscriptionId='sub-c';Status='Failed';Details='AuthorizationFailed'}
        ) | Export-Csv (Join-Path $script:run 'SubscriptionCollectionStatus.csv') -NoTypeInformation
        $null = Export-NimafCombinedCoverage -InventoryRun $script:run
        $rows = @(Import-Csv (Join-Path $script:run 'CombinedCoverage.csv'))
        $rows.Count | Should -Be 3
        @($rows | Where-Object { $_.Category -eq 'VirtualNetworks' }).Count | Should -Be 2
        $failure = $rows | Where-Object { $_.SubscriptionId -eq 'sub-c' }
        $failure.Status | Should -Be 'Failed'
        $failure.Category | Should -Be 'SubscriptionCollection'
        $failure.Note | Should -Be 'AuthorizationFailed'
    }
    It 'Generates High confidence for matching subnet observations and Unknown for missing peering evidence' {
        $folder = Join-Path $script:run 'sub-a'
        $rec = Join-Path $folder 'reconciliation'
        New-Item -Path $rec -ItemType Directory -Force | Out-Null
        @(
            [pscustomobject]@{Status='Matched'},
            [pscustomobject]@{Status='Matched'}
        ) | Export-Csv (Join-Path $rec 'subnet-Comparison.csv') -NoTypeInformation
        $null = Export-NimafCombinedCoverage -InventoryRun $script:run
        $rows = @(Import-Csv (Join-Path $script:run 'ReconciliationConfidence.csv'))
        $rows.Count | Should -Be 2
        ($rows | Where-Object Category -eq 'subnet').Confidence | Should -Be 'High'
        ($rows | Where-Object Category -eq 'peering').Confidence | Should -Be 'Unknown'
    }
    It 'Marks reconciliation Unknown when service API collection failed' {
        $folder = Join-Path $script:run 'sub-a'
        $rec = Join-Path $folder 'reconciliation'
        New-Item -Path $rec -ItemType Directory -Force | Out-Null
        [pscustomobject]@{Status='Matched'} | Export-Csv (Join-Path $rec 'subnet-Comparison.csv') -NoTypeInformation
        [pscustomobject]@{Kind='subnet';Status='CollectionFailed'} | Export-Csv (Join-Path $rec 'ServiceAPIObservations.csv') -NoTypeInformation
        $null = Export-NimafCombinedCoverage -InventoryRun $script:run
        $row = Import-Csv (Join-Path $script:run 'ReconciliationConfidence.csv') | Where-Object Category -eq 'subnet'
        $row.Confidence | Should -Be 'Unknown'
        $row.Failures | Should -Be '1'
    }
}
