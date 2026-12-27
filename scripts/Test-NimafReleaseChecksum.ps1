[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$ArchivePath,
 [Parameter(Mandatory)][string]$ChecksumFile
)
$ErrorActionPreference='Stop'
$archive=(Resolve-Path -LiteralPath $ArchivePath).Path
$checksum=(Resolve-Path -LiteralPath $ChecksumFile).Path
$filename=[IO.Path]::GetFileName($archive)
$entries=@(Get-Content -LiteralPath $checksum | Where-Object {$_ -match '^([a-fA-F0-9]{64})\s+\*?(.+)$'} | ForEach-Object {
 if($_ -match '^([a-fA-F0-9]{64})\s+\*?(.+)$'){
  [pscustomobject]@{Hash=$Matches[1].ToLowerInvariant();File=$Matches[2].Trim()}
 }
})
$matching=@($entries | Where-Object { [IO.Path]::GetFileName($_.File) -ceq $filename })
if($matching.Count -ne 1){throw "Expected exactly one SHA256SUMS entry for $filename; found $($matching.Count)."}
$actual=(Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
$valid=$actual -ceq $matching[0].Hash
[pscustomobject]@{File=$filename;Expected=$matching[0].Hash;Actual=$actual;Valid=$valid} | Format-List
if(-not $valid){throw 'SHA-256 verification FAILED. Do not deploy this artifact.'}
Write-Host 'SHA-256 verification PASSED.'
