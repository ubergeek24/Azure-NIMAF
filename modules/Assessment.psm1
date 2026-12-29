function ConvertTo-NimafAssessmentNsgRule {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [psobject]$InputObject
    )

    process {
        if ([string]::IsNullOrWhiteSpace($InputObject.NSGId)) {
            throw "NSGId is required."
        }

        if ([string]::IsNullOrWhiteSpace($InputObject.Rule)) {
            throw "Rule name is required."
        }

        if ([string]::IsNullOrWhiteSpace($InputObject.PropertiesJson)) {
            throw "PropertiesJson is required."
        }

        try {
            $Properties = $InputObject.PropertiesJson |
                ConvertFrom-Json -Depth 100 -ErrorAction Stop
        }
        catch {
            throw "Invalid PropertiesJson for NSG rule '$($InputObject.Rule)': $($_.Exception.Message)"
        }

        function Get-CombinedValues {
            param(
                [object]$Single,
                [object[]]$Multiple
            )

            $Values = @()

            if ($null -ne $Single -and
                -not [string]::IsNullOrWhiteSpace([string]$Single)) {
                $Values += [string]$Single
            }

            foreach ($Value in @($Multiple)) {
                if ($null -ne $Value -and
                    -not [string]::IsNullOrWhiteSpace([string]$Value)) {
                    $Values += [string]$Value
                }
            }

            return @($Values | Select-Object -Unique)
        }

        [pscustomobject]@{
            NSGId = [string]$InputObject.NSGId
            RuleName = [string]$InputObject.Rule
            Priority = [int]$InputObject.Priority
            Access = [string]$Properties.access
            Direction = [string]$Properties.direction
            Protocol = [string]$Properties.protocol

            SourceAddressPrefixes = @(
                Get-CombinedValues `
                    -Single $Properties.sourceAddressPrefix `
                    -Multiple $Properties.sourceAddressPrefixes
            )

            DestinationAddressPrefixes = @(
                Get-CombinedValues `
                    -Single $Properties.destinationAddressPrefix `
                    -Multiple $Properties.destinationAddressPrefixes
            )

            SourcePortRanges = @(
                Get-CombinedValues `
                    -Single $Properties.sourcePortRange `
                    -Multiple $Properties.sourcePortRanges
            )

            DestinationPortRanges = @(
                Get-CombinedValues `
                    -Single $Properties.destinationPortRange `
                    -Multiple $Properties.destinationPortRanges
            )
        }
    }
}

Export-ModuleMember -Function ConvertTo-NimafAssessmentNsgRule