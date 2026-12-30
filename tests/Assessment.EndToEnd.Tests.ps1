BeforeAll {
    $repo = Split-Path -Parent $PSScriptRoot
    $entry = Join-Path $repo 'Invoke-NimafAssessment.ps1'
    $headers = 'NSGId,Rule,Priority,Access,Direction,PropertiesJson'
    $nsg = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/lab/providers/Microsoft.Network/networkSecurityGroups/lab-nsg'
    function New-Row {
        param([string]$Name='ssh',[string]$Source='*',[string]$Port='22',
              [string]$Access='Allow',[string]$Direction='Inbound',[string]$Priority='100',
              [string]$NsgId=$nsg,[string]$JsonOverride='')
        $json = if ($JsonOverride) { $JsonOverride } else {
            @{ access=$Access; direction=$Direction; protocol='Tcp'; sourceAddressPrefix=$Source;
               sourceAddressPrefixes=@(); destinationPortRange=$Port; destinationPortRanges=@() } |
                ConvertTo-Json -Depth 10 -Compress
        }
        [pscustomobject]@{ NSGId=$NsgId; Rule=$Name; Priority=$Priority; Access=$Access;
                           Direction=$Direction; PropertiesJson=$json }
    }
    function Write-Rows {
        param([string]$Path,[object[]]$Rows)
        $file = Join-Path $Path 'NSGRules.csv'
        if ($Rows.Count) { $Rows | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding utf8 }
        else { Set-Content -LiteralPath $file -Value $headers -Encoding utf8 }
    }
    function Invoke-Case {
        param([string]$Run,[string]$Out)
        & $entry -InventoryRun $Run -OutputDirectory $Out -AssessmentTimeUtc ([datetime]'2026-12-29T20:00:00Z')
    }
}
Describe 'Offline assessment end-to-end contract' {
    BeforeEach {
        $run = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $run | Out-Null
        $out = Join-Path $run 'out'
    }
    It 'E2E-001 generates one NSG-001 finding for broad SSH' {
        Write-Rows $run @((New-Row))
        $summary=Invoke-Case $run $out
        $summary.FindingsCount | Should -Be 1
        $f=@(Get-Content (Join-Path $out 'AssessmentFindings.json') -Raw | ConvertFrom-Json)
        $f[0].RuleId | Should -Be 'NSG-001'
        $f[0].Severity | Should -Be 'Medium'
    }
    It 'E2E-002 produces zero findings for restricted SSH' {
        Write-Rows $run @((New-Row -Source '10.1.0.0/16'))
        (Invoke-Case $run $out).FindingsCount | Should -Be 0
    }
    It 'E2E-003 accepts header-only CSV but does not certify collection' {
        Write-Rows $run @()
        $s=Invoke-Case $run $out
        $s.RulesEvaluated | Should -Be 0
        $s.AssessmentStatus | Should -Be 'CompletedWithUnverifiedCollectionStatus'
    }
    It 'E2E-004 rejects missing CSV' {
        { Invoke-Case $run $out } | Should -Throw '*Missing NSGRules.csv*'
    }
    It 'E2E-005 rejects missing header' {
        Set-Content (Join-Path $run 'NSGRules.csv') 'NSGId,Rule,Priority' -Encoding utf8
        { Invoke-Case $run $out } | Should -Throw '*missing headers*'
    }
    It 'E2E-006 rejects malformed JSON' {
        Write-Rows $run @((New-Row -JsonOverride '{invalid-json}'))
        { Invoke-Case $run $out } | Should -Throw '*record 2 failed*'
    }
    It 'E2E-007 rejects invalid priority' {
        Write-Rows $run @((New-Row -Priority '50'))
        { Invoke-Case $run $out } | Should -Throw
    }
    It 'E2E-008 rejects malformed CIDR' {
        Write-Rows $run @((New-Row -Source '10.0.0.0/33'))
        { Invoke-Case $run $out } | Should -Throw
    }
    It 'E2E-009 deduplicates identical rows' {
        $row=New-Row
        Write-Rows $run @($row,$row)
        $s=Invoke-Case $run $out
        $s.FindingsCount | Should -Be 1
        $s.DuplicateFindings | Should -Be 1
    }
    It 'E2E-010 preserves distinct NSG rule findings' {
        Write-Rows $run @((New-Row -Name ssh),(New-Row -Name rdp -Port 3389))
        (Invoke-Case $run $out).FindingsCount | Should -Be 2
    }
    It 'E2E-011 keeps finding IDs stable across runs' {
        Write-Rows $run @((New-Row))
        $a=Join-Path $run 'a'; $b=Join-Path $run 'b'
        Invoke-Case $run $a | Out-Null
        Invoke-Case $run $b | Out-Null
        $x=Get-Content (Join-Path $a 'AssessmentFindings.json') -Raw | ConvertFrom-Json
        $y=Get-Content (Join-Path $b 'AssessmentFindings.json') -Raw | ConvertFrom-Json
        $x.FindingId | Should -Be $y.FindingId
    }
    It 'E2E-012 exports parseable empty JSON and CSV headers' {
        Write-Rows $run @()
        Invoke-Case $run $out | Out-Null
        $json=Get-Content (Join-Path $out 'AssessmentFindings.json') -Raw
        $json.Trim() | Should -Be '[]'
        (Get-Content (Join-Path $out 'AssessmentFindings.csv') -TotalCount 1) | Should -Match 'FindingId'
    }
    It 'E2E-013 refuses to overwrite an existing output directory' {
        Write-Rows $run @((New-Row))
        New-Item -ItemType Directory -Path $out | Out-Null
        Set-Content (Join-Path $out 'marker.txt') 'preserve'
        { Invoke-Case $run $out } | Should -Throw '*already exists*'
        (Get-Content (Join-Path $out 'marker.txt')) | Should -Be 'preserve'
    }
    It 'E2E-014 does not publish after mixed valid and invalid input' {
        Write-Rows $run @((New-Row),(New-Row -Priority 10))
        { Invoke-Case $run $out } | Should -Throw
        (Test-Path $out) | Should -BeFalse
    }
    It 'E2E-015 runs without Azure CLI or Az modules' {
        Write-Rows $run @((New-Row))
        (Invoke-Case $run $out).FindingsCount | Should -Be 1
    }
    It 'E2E-016 requires status file when strict completeness is requested' {
        Write-Rows $run @()
        { & $entry -InventoryRun $run -OutputDirectory $out -RequireCollectionStatus } | Should -Throw '*status required but missing*'
    }
    It 'E2E-017 does not certify collection status without a validated status schema' {
        Write-Rows $run @()
        Set-Content (Join-Path $run 'SubscriptionCollectionStatus.csv') 'Status`nSucceeded'
        { & $entry -InventoryRun $run -OutputDirectory $out -RequireCollectionStatus } | Should -Throw '*not been configured*'
    }
    It 'rejects conflicting evidence under the same finding identity' {
        Write-Rows $run @((New-Row -Port '22'),(New-Row -Port '22-23'))
        { Invoke-Case $run $out } | Should -Throw '*Conflicting evidence*'
    }
    It 'rejects mismatched top-level and JSON access' {
        $row=New-Row
        $row.Access='Deny'
        Write-Rows $run @($row)
        { Invoke-Case $run $out } | Should -Throw '*differs from PropertiesJson*'
    }
}
