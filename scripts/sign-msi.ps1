# Signs the finished GoOffice MSI packages (Authenticode, SHA-256, timestamped)
# and verifies each signature. Runs last: the wizard localization rewrites the
# packages after LibreOffice signed them during the build, which invalidates
# that earlier signature.
#
# Reads the environment exported by prepare-signing.ps1:
#   GOOFFICE_SIGN_DIR, PFXFILE, PFXPASSWORD, SIGNTOOL_ARGS, TIMESTAMPURL
param(
    [Parameter(Mandatory = $true)]
    [string]$Path      # one .msi file, or a directory containing .msi files
)

$ErrorActionPreference = 'Stop'

$signtool = Join-Path $env:GOOFFICE_SIGN_DIR 'signtool.exe'
if (-not (Test-Path -LiteralPath $signtool)) { throw "signtool.exe not found at $signtool" }

$signArgs = @('sign', '/fd', 'SHA256', '/td', 'SHA256', '/tr', $env:TIMESTAMPURL)
if ($env:SIGNTOOL_ARGS) {
    $signArgs += $env:SIGNTOOL_ARGS.Trim() -split '\s+'
} else {
    $signArgs += @('/f', ($env:PFXFILE -replace '/', '\'), '/p', $env:PFXPASSWORD)
}

$item = Get-Item -LiteralPath $Path
$packages = @()
if ($item.PSIsContainer) {
    $packages = @(Get-ChildItem -LiteralPath $item.FullName -Filter *.msi -File)
} else {
    $packages = @($item)
}
if ($packages.Count -eq 0) { throw "No MSI package found at $Path" }

foreach ($package in $packages) {
    & $signtool @signArgs $package.FullName | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "signtool failed on $($package.Name) (exit $LASTEXITCODE)" }
    $state = Get-AuthenticodeSignature -LiteralPath $package.FullName
    if ($state.Status -ne 'Valid') {
        throw "signature of $($package.Name) is '$($state.Status)': $($state.StatusMessage)"
    }
    Write-Host "Signed: $($package.Name) - $($state.SignerCertificate.Subject)"
}
