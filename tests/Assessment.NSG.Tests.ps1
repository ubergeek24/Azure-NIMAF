BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../modules/AssessmentRules.psm1') -Force
    function New-TestRule {
        param([string[]]$Sources=@('*'), [string[]]$Ports=@('22'),
              [string]$Protocol='Tcp', [string]$Access='Allow', [string]$Direction='Inbound')
        [pscustomobject]@{
            NSGId='/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/lab/providers/Microsoft.Network/networkSecurityGroups/lab-nsg'
            RuleName='ssh'; Priority=100; Access=$Access; Direction=$Direction; Protocol=$Protocol
            SourceAddressPrefixes=$Sources; DestinationPortRanges=$Ports
        }
    }
}
Describe 'NSG-001 offline configuration assessment' {
    It 'produces schema-aligned medium severity SSH finding' {
        $f=Test-NimafNsgAdministrativeExposure -Rule (New-TestRule)
        $f.RuleId | Should -Be 'NSG-001'
        $f.SchemaVersion | Should -Be '1.0.0'
        $f.RuleVersion | Should -Be '1.1.0'
        $f.Severity | Should -Be 'Medium'
        $f.Confidence | Should -Be 'High'
        $f.Evidence.AdministrativePorts | Should -Contain 22
        $f.Evidence.ExposureVerified | Should -BeFalse
        $f.SubscriptionId | Should -Be '00000000-0000-0000-0000-000000000000'
        $f.FindingId | Should -Match '^sha256:[a-f0-9]{64}$'
    }
    It 'keeps finding ID stable across runs' {
        $rule=New-TestRule
        $a=Test-NimafNsgAdministrativeExposure -Rule $rule -AssessmentTimeUtc ([datetime]'2026-01-01')
        $b=Test-NimafNsgAdministrativeExposure -Rule $rule -AssessmentTimeUtc ([datetime]'2026-02-01')
        $a.FindingId | Should -Be $b.FindingId
    }
    It 'detects unrestricted IPv6' {
        $f=Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('::/0'))
        $f.Evidence.BroadSourceMatches | Should -Contain '::/0'
    }
    It 'detects the Internet service tag' {
        $f=Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('Internet'))
        $f.Evidence.BroadSourceMatches | Should -Contain 'Internet'
    }
    It 'does not treat VirtualNetwork as Internet' {
        @(Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('VirtualNetwork'))).Count | Should -Be 0
    }
    It 'does not treat AzureLoadBalancer as Internet' {
        @(Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('AzureLoadBalancer'))).Count | Should -Be 0
    }
    It 'does not classify unknown well-formed tags as Internet' {
        Get-NimafNsgSourceClassification -SourcePrefix 'AzureCloud.westus' | Should -Be 'UnclassifiedServiceTag'
        @(Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('AzureCloud.westus'))).Count | Should -Be 0
    }
    It 'rejects malformed CIDR syntax' -ForEach @(
        @{ Prefix='10.0.0.0/' }, @{ Prefix='10.0.0.0/33' },
        @{ Prefix='2001:db8::/129' }, @{ Prefix='10.0.0.0/-1' },
        @{ Prefix='not-an-ip/24' }, @{ Prefix='10.0.0.0/24/1' }
    ) {
        { Get-NimafNsgSourceClassification -SourcePrefix $Prefix } | Should -Throw
    }
    It 'rejects invalid service-tag syntax' -ForEach @(
        @{ Prefix='Invalid Tag' }, @{ Prefix='@invalid' }, @{ Prefix='AzureCloud!' }
    ) {
        { Get-NimafNsgSourceClassification -SourcePrefix $Prefix } | Should -Throw
    }
    It 'ignores restricted IPv4 and IPv6 prefixes' {
        @(Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('10.0.0.0/8','2001:db8::/32'))).Count | Should -Be 0
    }
    It 'ignores deny, outbound, UDP and non-admin port rules' -ForEach @(
        @{ Access='Deny'; Direction='Inbound'; Protocol='Tcp'; Ports=@('22') },
        @{ Access='Allow'; Direction='Outbound'; Protocol='Tcp'; Ports=@('22') },
        @{ Access='Allow'; Direction='Inbound'; Protocol='Udp'; Ports=@('22') },
        @{ Access='Allow'; Direction='Inbound'; Protocol='Tcp'; Ports=@('443') }
    ) {
        $rule=New-TestRule -Access $Access -Direction $Direction -Protocol $Protocol -Ports $Ports
        @(Test-NimafNsgAdministrativeExposure -Rule $rule).Count | Should -Be 0
    }
    It 'detects administrative ports within a range' {
        $f=Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Ports @('20-25'))
        $f.Evidence.AdministrativePorts | Should -Contain 22
    }
    It 'rejects malformed port ranges' {
        { Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Ports @('65536')) } | Should -Throw
    }
    It 'adapts a normalized NSGRules.csv-style record' {
        $row=[pscustomobject]@{
            NSGId=(New-TestRule).NSGId; Rule='ssh'; Priority='100'
            PropertiesJson='{"access":"Allow","direction":"Inbound","protocol":"Tcp","sourceAddressPrefix":"*","sourceAddressPrefixes":[],"destinationPortRange":"22","destinationPortRanges":[]}'
        }
        $normalized=ConvertTo-NimafAssessmentNsgRule -InputObject $row
        $normalized.SourceAddressPrefixes | Should -Contain '*'
        (Test-NimafNsgAdministrativeExposure -Rule $normalized).RuleId | Should -Be 'NSG-001'
    }
    It 'classifies case-insensitive built-in service tags' -ForEach @(
        @{ Prefix='internet'; Expected='InternetServiceTag' },
        @{ Prefix='INTERNET'; Expected='InternetServiceTag' },
        @{ Prefix='virtualnetwork'; Expected='VirtualNetworkServiceTag' },
        @{ Prefix='AZURELOADBALANCER'; Expected='AzureInfrastructureServiceTag' }
    ) {
        Get-NimafNsgSourceClassification -SourcePrefix $Prefix | Should -Be $Expected
    }
    It 'recognizes well-formed region-qualified unknown tags without claiming exposure' -ForEach @(
        @{ Prefix='AzureCloud.eastus' }, @{ Prefix='Storage.WestUS2' },
        @{ Prefix='CustomTag_1' }
    ) {
        Get-NimafNsgSourceClassification -SourcePrefix $Prefix | Should -Be 'UnclassifiedServiceTag'
    }
    It 'rejects malformed tag separators and whitespace' -ForEach @(
        @{ Prefix='AzureCloud..eastus' }, @{ Prefix='AzureCloud.' },
        @{ Prefix='.AzureCloud' }, @{ Prefix='AzureCloud eastus' },
        @{ Prefix='Internet ' }, @{ Prefix='AzureCloud--eastus' }
    ) {
        { Get-NimafNsgSourceClassification -SourcePrefix $Prefix } | Should -Throw
    }
    It 'does not confuse an unknown tag with the Internet service tag' {
        @(Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @('InternetExtra'))).Count | Should -Be 0
    }
    It 'rejects empty source and port lists' {
        { Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Sources @()) } | Should -Throw
        { Test-NimafNsgAdministrativeExposure -Rule (New-TestRule -Ports @()) } | Should -Throw
    }
    It 'includes all schema fields and a UTC timestamp' {
        $f=Test-NimafNsgAdministrativeExposure -Rule (New-TestRule) -AssessmentTimeUtc ([datetime]'2026-12-29T20:00:00Z')
        foreach ($key in @('SchemaVersion','FindingId','RuleId','RuleVersion','SubscriptionId','ResourceId',
                          'Category','Severity','Confidence','Title','Description','Evidence',
                          'Recommendation','AssessmentTimeUtc','Status')) {
            $f.PSObject.Properties.Name | Should -Contain $key
        }
        $f.AssessmentTimeUtc | Should -Be '2026-12-29T20:00:00Z'
    }
    It 'rejects an unsupported protocol' {
        $Rule = New-TestRule
        $Rule.Protocol = 'InvalidProtocol'
        {
        Test-NimafNsgAdministrativeExposure -Rule $Rule
        } | Should -Throw
    }
    It 'rejects an invalid NSG priority' {
        $Rule = New-TestRule
        $Rule.Priority = 50
        {
        Test-NimafNsgAdministrativeExposure -Rule $Rule
        } | Should -Throw
    }
    It 'rejects an unsupported protocol' {
    $Rule = New-TestRule
    $Rule.Protocol = 'InvalidProtocol'
        {
        Test-NimafNsgAdministrativeExposure -Rule $Rule
        } | Should -Throw
    }
    It 'detects multiple administrative ports without duplicate findings' {
        $Rule = New-TestRule -Ports @('22','3389','5985')

        $Findings = @(
            Test-NimafNsgAdministrativeExposure -Rule $Rule
        )

        $Findings.Count | Should -Be 1

        $Findings[0].Evidence.AdministrativePorts |
            Should -Contain 22

        $Findings[0].Evidence.AdministrativePorts |
            Should -Contain 3389

        $Findings[0].Evidence.AdministrativePorts |
            Should -Contain 5985
    }
    It 'rejects malformed PropertiesJson' {
        $Row = [pscustomobject]@{
            NSGId = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/lab/providers/Microsoft.Network/networkSecurityGroups/test-nsg'
            Rule = 'ssh'
            Priority = '100'
            PropertiesJson = '{invalid-json}'
        }
        {
            ConvertTo-NimafAssessmentNsgRule -InputObject $Row
        } | Should -Throw
    }

}

