BeforeAll {
    Import-Module (
        Join-Path $PSScriptRoot '../modules/Assessment.psm1'
    ) -Force
}

Describe 'NSG assessment adapter' {

    BeforeAll {
        $TestRow = [pscustomobject]@{
            NSGId = '/subscriptions/test/resourceGroups/lab/providers/Microsoft.Network/networkSecurityGroups/test-nsg'
            Rule = 'ssh'
            Priority = '100'
            Access = 'Allow'
            Direction = 'Inbound'
            PropertiesJson = @{
                access = 'Allow'
                direction = 'Inbound'
                protocol = 'Tcp'
                sourceAddressPrefix = '*'
                sourceAddressPrefixes = @()
                destinationAddressPrefix = '*'
                destinationAddressPrefixes = @()
                sourcePortRange = '*'
                sourcePortRanges = @()
                destinationPortRange = '22'
                destinationPortRanges = @()
            } | ConvertTo-Json -Depth 10 -Compress
        }
    }

    It 'converts an NSGRules.csv row into an assessment object' {

        $Result = ConvertTo-NimafAssessmentNsgRule -InputObject $TestRow

        $Result.RuleName | Should -Be 'ssh'
        $Result.Priority | Should -Be 100
        $Result.Protocol | Should -Be 'Tcp'
        $Result.SourceAddressPrefixes | Should -Contain '*'
        $Result.DestinationPortRanges | Should -Contain '22'
    }

    It 'rejects invalid JSON' {

        $InvalidRow = $TestRow.PSObject.Copy()
        $InvalidRow.PropertiesJson = '{invalid-json}'

        {
            ConvertTo-NimafAssessmentNsgRule -InputObject $InvalidRow
        } | Should -Throw
    }

    It 'rejects missing NSG identifiers' {

        $InvalidRow = $TestRow.PSObject.Copy()
        $InvalidRow.NSGId = ''

        {
            ConvertTo-NimafAssessmentNsgRule -InputObject $InvalidRow
        } | Should -Throw
    }
}