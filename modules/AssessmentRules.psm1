Set-StrictMode -Version Latest

function New-NimafFindingId {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RuleId,
          [Parameter(Mandatory)][string]$ResourceId,
          [Parameter(Mandatory)][string]$RuleName)
    $parts = @($RuleId, $ResourceId, $RuleName) | ForEach-Object { $_.Trim().ToLowerInvariant() }
    $bytes = [Text.Encoding]::UTF8.GetBytes(($parts -join '|'))
    $hash = [Security.Cryptography.SHA256]::HashData($bytes)
    return 'sha256:' + [Convert]::ToHexString($hash).ToLowerInvariant()
}

function Get-NimafNsgSourceClassification {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$SourcePrefix)
    $prefix = $SourcePrefix.Trim()
    if (-not $prefix) { throw 'Source prefix is empty.' }
    if ($prefix -ne $SourcePrefix) { throw 'Source prefix has surrounding whitespace.' }
    switch ($prefix.ToLowerInvariant()) {
        '*' { return 'Unrestricted' }
        'internet' { return 'InternetServiceTag' }
        'virtualnetwork' { return 'VirtualNetworkServiceTag' }
        'azureloadbalancer' { return 'AzureInfrastructureServiceTag' }
    }
    if ($prefix.Contains('/')) {
        $parts = $prefix.Split('/')
        if ($parts.Count -ne 2 -or -not $parts[0] -or $parts[1] -notmatch '^[0-9]{1,3}$') {
            throw "Malformed CIDR prefix: $prefix"
        }
        $address = $null
        if (-not [Net.IPAddress]::TryParse($parts[0], [ref]$address)) {
            throw "Malformed CIDR address: $prefix"
        }
        $length = [int]$parts[1]
        $max = if ($address.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork) { 32 } else { 128 }
        if ($length -gt $max) { throw "Invalid CIDR prefix length: $prefix" }
        if ($length -eq 0) { return 'Unrestricted' }
        return 'SpecificAddressRange'
    }
    $address = $null
    if ([Net.IPAddress]::TryParse($prefix, [ref]$address)) { return 'SpecificAddressRange' }
    # Only these built-in tags have explicit semantics in this offline rule.
    # Unknown tags must not be silently treated as safe or as internet exposure.
    if ($prefix -match '^[A-Za-z][A-Za-z0-9]*(?:[._-][A-Za-z0-9]+)*$') { return 'UnclassifiedServiceTag' }
    throw "Invalid source prefix or service tag: $prefix"
}

function ConvertTo-NimafAssessmentNsgRule {
    [CmdletBinding()]
    param([Parameter(Mandatory, ValueFromPipeline)][psobject]$InputObject)
    process {
        foreach ($key in @('NSGId','Rule','Priority','PropertiesJson')) {
            if ($null -eq $InputObject.PSObject.Properties[$key] -or
                [string]::IsNullOrWhiteSpace([string]$InputObject.$key)) {
                throw "NSG CSV row missing $key."
            }
        }
        try { $props = ConvertFrom-Json -InputObject ([string]$InputObject.PropertiesJson) -Depth 100 -ErrorAction Stop }
        catch { throw "Invalid PropertiesJson for $($InputObject.Rule): $($_.Exception.Message)" }
        $priority = 0
        if (-not [int]::TryParse([string]$InputObject.Priority, [ref]$priority) -or $priority -lt 100 -or $priority -gt 4096) {
            throw 'NSG rule priority must be an integer from 100 through 4096.'
        }
        foreach ($key in @('access','direction','protocol')) {
            if ($null -eq $props.PSObject.Properties[$key] -or [string]::IsNullOrWhiteSpace([string]$props.$key)) {
                throw "PropertiesJson missing $key."
            }
        }
        $singleSource = if ($null -ne $props.PSObject.Properties['sourceAddressPrefix']) { $props.sourceAddressPrefix } else { $null }
        $multiSource = if ($null -ne $props.PSObject.Properties['sourceAddressPrefixes']) { $props.sourceAddressPrefixes } else { @() }
        $singlePort = if ($null -ne $props.PSObject.Properties['destinationPortRange']) { $props.destinationPortRange } else { $null }
        $multiPort = if ($null -ne $props.PSObject.Properties['destinationPortRanges']) { $props.destinationPortRanges } else { @() }
        $src = @(@($singleSource) + @($multiSource) | Where-Object { $null -ne $_ -and [string]$_ -ne '' } | ForEach-Object { [string]$_ })
        $dst = @(@($singlePort) + @($multiPort) | Where-Object { $null -ne $_ -and [string]$_ -ne '' } | ForEach-Object { [string]$_ })
        [pscustomobject]@{
            NSGId = [string]$InputObject.NSGId
            RuleName = [string]$InputObject.Rule
            Priority = $priority
            Access = [string]$props.access
            Direction = [string]$props.direction
            Protocol = [string]$props.protocol
            SourceAddressPrefixes = @($src | Select-Object -Unique)
            DestinationPortRanges = @($dst | Select-Object -Unique)
        }
    }
}

function Test-NimafNsgAdministrativeExposure {
    [CmdletBinding()]
    param([Parameter(Mandatory, ValueFromPipeline)][psobject]$Rule,
          [int[]]$AdministrativePorts = @(22,3389,5985,5986),
          [datetime]$AssessmentTimeUtc = [datetime]::UtcNow)
    process {
        foreach ($key in @('NSGId','RuleName','Priority','Access','Direction','Protocol','SourceAddressPrefixes','DestinationPortRanges')) {
            if ($null -eq $Rule.PSObject.Properties[$key]) { throw "NSG-001 missing $key." }
        }
        if ([string]::IsNullOrWhiteSpace([string]$Rule.NSGId) -or [string]::IsNullOrWhiteSpace([string]$Rule.RuleName)) {
            throw 'NSG-001 requires NSGId and RuleName.'
        }
        if ([string]$Rule.NSGId -notmatch '(?i)^/subscriptions/([0-9a-f-]{36})/resourcegroups/[^/]+/providers/microsoft\.network/networksecuritygroups/[^/]+$') {
            throw 'NSG-001 requires a valid NSG resource ID.'
        }
        $subscriptionId = $Matches[1]
        $priority = 0
        if (-not [int]::TryParse([string]$Rule.Priority,[ref]$priority) -or $priority -lt 100 -or $priority -gt 4096) {
            throw 'NSG-001 invalid priority.'
        }
        if ([string]$Rule.Direction -notin @('Inbound','Outbound') -or [string]$Rule.Access -notin @('Allow','Deny') -or
            [string]$Rule.Protocol -notin @('Tcp','Udp','*','Icmp','Esp','Ah')) {
            throw 'NSG-001 invalid direction, access, or protocol.'
        }
        $sources = @($Rule.SourceAddressPrefixes | Where-Object { $null -ne $_ -and -not [string]::IsNullOrWhiteSpace([string]$_) })
        $ports = @($Rule.DestinationPortRanges | Where-Object { $null -ne $_ -and -not [string]::IsNullOrWhiteSpace([string]$_) })
        if ($sources.Count -eq 0 -or $ports.Count -eq 0) { throw 'NSG-001 requires source prefixes and destination ports.' }
        $classifications = @(
            foreach ($source in $sources) {
                [pscustomobject]@{ Prefix = [string]$source; Classification = Get-NimafNsgSourceClassification -SourcePrefix ([string]$source) }
            }
        )
        $matchedPorts = [Collections.Generic.HashSet[int]]::new()
        foreach ($item in $ports) {
            $expression = ([string]$item).Trim()
            if ($expression -eq '*') { $start = 0; $end = 65535 }
            elseif ($expression -match '^([0-9]{1,5})-([0-9]{1,5})$') { $start = [int]$Matches[1]; $end = [int]$Matches[2] }
            elseif ($expression -match '^[0-9]{1,5}$') { $start = [int]$expression; $end = $start }
            else { throw "Invalid destination port expression: $expression" }
            if ($start -lt 0 -or $end -gt 65535 -or $start -gt $end) { throw "Invalid destination port range: $expression" }
            foreach ($admin in $AdministrativePorts) { if ($admin -ge $start -and $admin -le $end) { [void]$matchedPorts.Add($admin) } }
        }
        if ([string]$Rule.Direction -ne 'Inbound' -or [string]$Rule.Access -ne 'Allow' -or
            [string]$Rule.Protocol -notin @('Tcp','*')) { return }
        $broad = @($classifications | Where-Object { $_.Classification -in @('Unrestricted','InternetServiceTag') } | ForEach-Object { $_.Prefix })
        if ($broad.Count -eq 0 -or $matchedPorts.Count -eq 0) { return }
        $adminPorts = @($matchedPorts | Sort-Object)
        $id = New-NimafFindingId -RuleId 'NSG-001' -ResourceId ([string]$Rule.NSGId) -RuleName ([string]$Rule.RuleName)
        [pscustomobject]@{
            SchemaVersion = '1.0.0'
            FindingId = $id
            RuleId = 'NSG-001'
            RuleVersion = '1.1.0'
            SubscriptionId = $subscriptionId
            ResourceId = [string]$Rule.NSGId
            Category = 'NSG'
            Severity = 'Medium'
            Confidence = 'High'
            Title = 'Broad inbound administrative access'
            Description = "NSG rule '$($Rule.RuleName)' allows inbound administrative TCP traffic from a broad source. Effective reachability is not verified."
            Evidence = [pscustomobject]@{
                NSGId = [string]$Rule.NSGId
                RuleName = [string]$Rule.RuleName
                Priority = $priority
                Direction = [string]$Rule.Direction
                Access = [string]$Rule.Access
                Protocol = [string]$Rule.Protocol
                SourceAddressPrefixes = $sources
                SourceClassifications = $classifications
                BroadSourceMatches = $broad
                DestinationPortRanges = $ports
                AdministrativePorts = $adminPorts
                ExposureVerified = $false
                EffectiveRulesVerified = $false
                NSGAssociationVerified = $false
                PublicReachabilityVerified = $false
            }
            Recommendation = 'Restrict administrative sources and verify NSG associations, effective rules, and reachability.'
            AssessmentTimeUtc = $AssessmentTimeUtc.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
            Status = 'Open'
        }
    }
}
Export-ModuleMember -Function New-NimafFindingId, Get-NimafNsgSourceClassification, ConvertTo-NimafAssessmentNsgRule, Test-NimafNsgAdministrativeExposure
