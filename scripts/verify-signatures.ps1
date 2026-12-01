# Reports the Authenticode signature state of a GoOffice Windows build:
#   - every PE image under the LibreOffice install tree (what gets installed)
#   - every DLL the MSI packages embed in their Binary table (custom actions,
#     which Windows Installer extracts to MSI*.tmp at install time)
#   - the MSI packages themselves
# The report is always written and the script never throws on a finding; the
# exit code is 1 only with -FailOnUnsigned and something unsigned or invalid,
# so that the artifacts of a bad build can still be inspected.
param(
    [string]$Instdir,
    [string[]]$Msi = @(),
    [Parameter(Mandatory = $true)]
    [string]$ReportPath,
    [switch]$FailOnUnsigned
)

$ErrorActionPreference = 'Stop'

function Test-PEImage([string]$Path) {
    try {
        $fs = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            return ($fs.ReadByte() -eq 0x4D -and $fs.ReadByte() -eq 0x5A)
        } finally {
            $fs.Dispose()
        }
    } catch {
        return $false
    }
}

function Get-SignatureState([string]$Path) {
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    $signer = ''
    if ($sig.SignerCertificate) { $signer = $sig.SignerCertificate.Subject }
    [pscustomobject]@{ Status = [string]$sig.Status; Signer = $signer }
}

function New-Bucket {
    @{ total = 0; valid = 0; unsigned = @(); invalid = @() }
}

function Add-Finding($Bucket, [string]$Label, $State) {
    $Bucket.total++
    switch ($State.Status) {
        'Valid'     { $Bucket.valid++ }
        'NotSigned' { $Bucket.unsigned += $Label }
        default     { $Bucket.invalid += "$Label ($($State.Status))" }
    }
}

# Extracts the PE images of an MSI's Binary table to $OutDir and returns
# their paths. ReadStream with the "bytes" format yields one character per
# byte, so Latin-1 maps it back losslessly.
function Get-MsiBinaryTableImages([string]$MsiPath, [string]$OutDir) {
    $inst = New-Object -ComObject WindowsInstaller.Installer
    $db = $null
    $view = $null
    $images = @()
    try {
        $db = $inst.GetType().InvokeMember('OpenDatabase', 'InvokeMethod', $null, $inst, @($MsiPath, 0))
        $view = $db.GetType().InvokeMember('OpenView', 'InvokeMethod', $null, $db, @('SELECT `Name`, `Data` FROM `Binary`'))
        $view.GetType().InvokeMember('Execute', 'InvokeMethod', $null, $view, $null) | Out-Null
        while ($true) {
            $rec = $view.GetType().InvokeMember('Fetch', 'InvokeMethod', $null, $view, $null)
            if (-not $rec) { break }
            $name = $rec.GetType().InvokeMember('StringData', 'GetProperty', $null, $rec, @(1))
            $size = [int]$rec.GetType().InvokeMember('DataSize', 'GetProperty', $null, $rec, @(2))
            $raw = $rec.GetType().InvokeMember('ReadStream', 'InvokeMethod', $null, $rec, @(2, $size, 1))
            if (-not $raw -or $raw.Length -lt 2) { continue }
            $bytes = [Text.Encoding]::GetEncoding(28591).GetBytes([string]$raw)
            if ($bytes[0] -ne 0x4D -or $bytes[1] -ne 0x5A) { continue }
            $target = Join-Path $OutDir "$name.dll"
            [IO.File]::WriteAllBytes($target, $bytes)
            $images += $target
        }
    } finally {
        if ($view) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($view) }
        if ($db) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($db) }
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($inst)
    }
    return $images
}

$peExtensions = '.exe', '.dll', '.pyd', '.ocx', '.cpl', '.com', '.scr', '.bin'
$signers = @{}

$report = [ordered]@{
    instdir = New-Bucket
    msi_binary_table = New-Bucket
    msi_packages = @()
}

if ($Instdir) {
    $root = (Resolve-Path -LiteralPath $Instdir).Path
    $bucket = $report.instdir
    Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $peExtensions -contains $_.Extension.ToLowerInvariant() } |
        ForEach-Object {
            if (-not (Test-PEImage $_.FullName)) { return }
            $state = Get-SignatureState $_.FullName
            $relative = $_.FullName.Substring($root.Length).TrimStart('\')
            Add-Finding $bucket $relative $state
            if ($state.Status -eq 'Valid') { $signers[$state.Signer] = $true }
        }
}

if ($Msi.Count -gt 0) {
    $scratch = Join-Path ([IO.Path]::GetDirectoryName($ReportPath)) 'msi-binary-table'
    foreach ($msiPath in $Msi) {
        $item = Get-Item -LiteralPath $msiPath
        $state = Get-SignatureState $item.FullName
        $report.msi_packages += [ordered]@{ file = $item.Name; status = $state.Status; signer = $state.Signer }
        if ($state.Status -eq 'Valid') { $signers[$state.Signer] = $true }

        $packageScratch = Join-Path $scratch $item.BaseName
        New-Item -ItemType Directory -Force -Path $packageScratch | Out-Null
        $bucket = $report.msi_binary_table
        foreach ($image in (Get-MsiBinaryTableImages $item.FullName $packageScratch)) {
            $state = Get-SignatureState $image
            Add-Finding $bucket "$($item.Name):$([IO.Path]::GetFileName($image))" $state
            if ($state.Status -eq 'Valid') { $signers[$state.Signer] = $true }
        }
    }
}

$report['signers'] = @($signers.Keys | Sort-Object)
$reportDir = [IO.Path]::GetDirectoryName($ReportPath)
if ($reportDir) { New-Item -ItemType Directory -Force -Path $reportDir | Out-Null }
[IO.File]::WriteAllText($ReportPath, ($report | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false))

function Show-Bucket([string]$Title, $Bucket) {
    Write-Host ("{0}: {1} images, {2} valid, {3} unsigned, {4} invalid" -f `
        $Title, $Bucket.total, $Bucket.valid, $Bucket.unsigned.Count, $Bucket.invalid.Count)
    $findings = @($Bucket.unsigned) + @($Bucket.invalid)
    $findings | Select-Object -First 40 | ForEach-Object { Write-Host "    $_" }
    if ($findings.Count -gt 40) { Write-Host "    ... and $($findings.Count - 40) more" }
}

Write-Host '=== Signature report ==='
if ($Instdir) { Show-Bucket 'Install tree' $report.instdir }
foreach ($package in $report.msi_packages) {
    Write-Host ("Package {0}: {1} - {2}" -f $package.file, $package.status, $package.signer)
}
if ($Msi.Count -gt 0) { Show-Bucket 'DLLs embedded in the MSI packages' $report.msi_binary_table }
Write-Host "Signers: $($report.signers -join ' | ')"
Write-Host "Report written to $ReportPath"

$bad = 0
foreach ($bucket in $report.instdir, $report.msi_binary_table) {
    $bad += $bucket.unsigned.Count + $bucket.invalid.Count
}
$bad += @($report.msi_packages | Where-Object { $_.status -ne 'Valid' }).Count
if ($FailOnUnsigned -and $bad -gt 0) {
    Write-Host "FAILED: $bad unsigned or invalid item(s)."
    exit 1
}
exit 0
