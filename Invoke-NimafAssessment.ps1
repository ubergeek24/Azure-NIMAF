#requires -Version 7.2
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$InventoryRun,
    [string]$OutputDirectory,
    [datetime]$AssessmentTimeUtc = [datetime]::UtcNow,
    [switch]$RequireCollectionStatus
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$modulePath = Join-Path $root 'modules/AssessmentRules.psm1'
if (-not (Test-Path -LiteralPath $modulePath -PathType Leaf)) { throw "Missing assessment rules module: $modulePath" }
Import-Module $modulePath -Force -ErrorAction Stop
foreach ($name in @('ConvertTo-NimafAssessmentNsgRule','Test-NimafNsgAdministrativeExposure')) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) { throw "Required module export missing: $name" }
}
if (-not (Test-Path -LiteralPath $InventoryRun -PathType Container)) { throw "Inventory directory missing: $InventoryRun" }
$InventoryRun = (Resolve-Path -LiteralPath $InventoryRun).Path
if (-not $OutputDirectory) { $OutputDirectory = Join-Path $InventoryRun 'assessment' }
$csvPath = Join-Path $InventoryRun 'NSGRules.csv'
if (-not (Test-Path -LiteralPath $csvPath -PathType Leaf)) { throw "Missing NSGRules.csv: $csvPath" }

# Optional strict completeness policy; schema of collection-status report is not assumed.
if ($RequireCollectionStatus) {
    $statusPath = Join-Path $InventoryRun 'SubscriptionCollectionStatus.csv'
    if (-not (Test-Path -LiteralPath $statusPath -PathType Leaf)) {
        throw "Collection status required but missing: $statusPath"
    }
    throw 'Collection-status interpretation has not been configured; cannot certify completeness.'
}

# Use ConvertFrom-Csv for header parsing, including quoted names and BOM.
$raw = Get-Content -LiteralPath $csvPath -Raw -Encoding utf8
if ([string]::IsNullOrWhiteSpace($raw)) { throw 'NSGRules.csv is empty.' }
$raw = $raw.TrimStart([char]0xFEFF)
$firstLine = ($raw -split '\r?\n', 2)[0]
if (-not $firstLine.Trim()) { throw 'NSGRules.csv has no header.' }
$headerNames = @($firstLine -split ',' | ForEach-Object { $_.Trim().Trim('"') })
$required = @('NSGId','Rule','Priority','Access','Direction','PropertiesJson')
if (@($headerNames | Where-Object { -not $_ }).Count -gt 0 -or @($headerNames | Select-Object -Unique).Count -ne $headerNames.Count) {
    throw 'NSGRules.csv has empty or duplicate headers.'
}
$missing = @($required | Where-Object { $_ -notin $headerNames })
if ($missing.Count) { throw "NSGRules.csv missing headers: $($missing -join ', ')" }
$rows = @(Import-Csv -LiteralPath $csvPath -Encoding utf8)
$findings = [Collections.Generic.List[object]]::new()
$line = 1
foreach ($row in $rows) {
    $line++
    try {
        if ([string]$row.Access -ne [string]((ConvertFrom-Json -InputObject $row.PropertiesJson -Depth 100).access) -or
            [string]$row.Direction -ne [string]((ConvertFrom-Json -InputObject $row.PropertiesJson -Depth 100).direction)) {
            throw 'Top-level Access/Direction differs from PropertiesJson.'
        }
        $rule = ConvertTo-NimafAssessmentNsgRule -InputObject $row
        foreach ($finding in @(Test-NimafNsgAdministrativeExposure -Rule $rule -AssessmentTimeUtc $AssessmentTimeUtc)) {
            if ($null -ne $finding) { $findings.Add($finding) }
        }
    } catch { throw "NSGRules.csv record $line failed: $($_.Exception.Message)" }
}
$unique = [Collections.Generic.List[object]]::new()
$seen = @{}
foreach ($finding in $findings) {
    $key = [string]$finding.FindingId
    $signature = "{0}|{1}|{2}" -f $finding.RuleId, $finding.ResourceId, ($finding.Evidence | ConvertTo-Json -Depth 30 -Compress)
    if ($seen.ContainsKey($key)) {
        if ($seen[$key] -cne $signature) { throw "Conflicting evidence for finding ID $key" }
        continue
    }
    $seen[$key] = $signature
    $unique.Add($finding)
}
$ordered = @($unique | Sort-Object FindingId)
$utc = $AssessmentTimeUtc.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$summary = [ordered]@{
    SchemaVersion='1.0.0'; AssessmentStatus='CompletedWithUnverifiedCollectionStatus'
    InventoryRun=$InventoryRun; AssessmentTimeUtc=$utc; RulesEvaluated=$rows.Count
    FindingsCount=$ordered.Count; DuplicateFindings=($findings.Count - $ordered.Count)
    FindingsBySeverity=[ordered]@{
        Critical=@($ordered | Where-Object Severity -eq Critical).Count
        High=@($ordered | Where-Object Severity -eq High).Count
        Medium=@($ordered | Where-Object Severity -eq Medium).Count
        Low=@($ordered | Where-Object Severity -eq Low).Count
        Informational=@($ordered | Where-Object Severity -eq Informational).Count
    }
}
$columns = @('FindingId','RuleId','RuleVersion','SubscriptionId','ResourceId','Category','Severity','Confidence','Title','Description','Recommendation','AssessmentTimeUtc','Status','EvidenceJson')
$flat = @(foreach ($finding in $ordered) {
    $item = [ordered]@{}
    foreach ($column in $columns) {
        if ($column -eq 'EvidenceJson') { $item[$column] = $finding.Evidence | ConvertTo-Json -Depth 30 -Compress }
        else { $item[$column] = $finding.$column }
    }
    [pscustomobject]$item
})
# Stage all outputs in the destination's parent filesystem. No existing files are touched on validation failure.
$parent = Split-Path -Parent ([IO.Path]::GetFullPath($OutputDirectory))
if (-not (Test-Path -LiteralPath $parent -PathType Container)) { throw "Output parent directory missing: $parent" }
$stage = Join-Path $parent ('.nimaf-stage-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null
try {
    $json = ConvertTo-Json -InputObject $ordered -Depth 40
    Set-Content -LiteralPath (Join-Path $stage 'AssessmentFindings.json') -Value $json -Encoding utf8
    $csvOut = Join-Path $stage 'AssessmentFindings.csv'
    if ($flat.Count) { $flat | Export-Csv -LiteralPath $csvOut -NoTypeInformation -Encoding utf8 }
    else { Set-Content -LiteralPath $csvOut -Value (($columns | ForEach-Object { '"' + $_ + '"' }) -join ',') -Encoding utf8 }
    Set-Content -LiteralPath (Join-Path $stage 'AssessmentSummary.json') -Value ($summary | ConvertTo-Json -Depth 20) -Encoding utf8
    if (Test-Path -LiteralPath $OutputDirectory) { throw "Output directory already exists; refusing to overwrite: $OutputDirectory" }
    Move-Item -LiteralPath $stage -Destination $OutputDirectory -ErrorAction Stop
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
[pscustomobject]$summary
