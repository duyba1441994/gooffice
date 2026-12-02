# Prepares Authenticode code signing on a Windows GitHub runner and exports the
# variables LibreOffice's signing hook (postprocess/signing) reads.
#
#   -Mode test  : throwaway self-signed certificate. Proves the pipeline works;
#                 the signatures are trusted only on the runner itself.
#   -Mode pfx   : a real certificate supplied as repository secrets
#                 CODESIGN_PFX (base64) and CODESIGN_PFX_PASSWORD.
#   -Mode store : the key is already usable through a certificate store or
#                 cloud KSP (installed by an earlier, provider-specific step);
#                 secret CODESIGN_SIGNTOOL_ARGS selects it, e.g.
#                 "/sha1 <thumbprint>".
#
# Optional: CODESIGN_TIMESTAMP_URL (default: DigiCert RFC 3161 service).
#
# Fails fast, before the multi-hour build, if signing does not work.
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('test', 'pfx', 'store')]
    [string]$Mode
)

$ErrorActionPreference = 'Stop'

$signDir = Join-Path $env:RUNNER_TEMP 'sign'
New-Item -ItemType Directory -Force -Path $signDir | Out-Null

# LibreOffice's signing.pl hands an unquoted command to cmd.exe, and the
# Windows SDK keeps signtool.exe under a path with spaces: run a copy from a
# space-free directory instead of putting the SDK directory on PATH.
$sdkBin = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
$sdkTool = Get-ChildItem $sdkBin -Recurse -Filter signtool.exe -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match '\\x64\\signtool\.exe$' } |
    Sort-Object { [version]$_.Directory.Parent.Name } |
    Select-Object -Last 1
if (-not $sdkTool) { throw "signtool.exe not found under $sdkBin" }
$signtool = Join-Path $signDir 'signtool.exe'
Copy-Item $sdkTool.FullName $signtool -Force
Write-Host "signtool: $($sdkTool.FullName)"

$timestampUrl = if ($env:CODESIGN_TIMESTAMP_URL) { $env:CODESIGN_TIMESTAMP_URL } else { 'http://timestamp.digicert.com' }
$extraArgs = ''
if ($env:CODESIGN_SIGNTOOL_ARGS) { $extraArgs = $env:CODESIGN_SIGNTOOL_ARGS.Trim() }

$pfx = ''
$password = ''
if ($Mode -eq 'test') {
    $password = [guid]::NewGuid().ToString('N')
    $pfx = Join-Path $signDir 'test.pfx'
    $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject 'CN=GoOffice CI Test Signing' `
        -CertStoreLocation 'Cert:\CurrentUser\My' -KeyExportPolicy Exportable -KeyLength 2048 `
        -HashAlgorithm SHA256 -NotAfter (Get-Date).AddDays(3)
    $secure = ConvertTo-SecureString $password -AsPlainText -Force
    Export-PfxCertificate -Cert $cert -FilePath $pfx -Password $secure | Out-Null
    Write-Host 'Test certificate created and exported.'
    # Trust the test root on this ephemeral runner so that signature checks
    # below and in verify-signatures.ps1 report "Valid" instead of untrusted.
    # Deliberately the machine store: importing a root into the user store
    # raises a confirmation dialog that never appears, nor returns, in the
    # runner's session.
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $isAdmin = (New-Object Security.Principal.WindowsPrincipal $identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) { throw 'test mode needs an administrator account to trust the test root' }
    $cer = Join-Path $signDir 'test.cer'
    Export-Certificate -Cert $cert -FilePath $cer -Type CERT | Out-Null
    foreach ($store in 'Root', 'TrustedPublisher') {
        Import-Certificate -FilePath $cer -CertStoreLocation "Cert:\LocalMachine\$store" | Out-Null
    }
    Write-Host 'Test root trusted in the machine store.'
    # Sign with the PFX only, exactly like a real build.
    Remove-Item "Cert:\CurrentUser\My\$($cert.Thumbprint)"
    Write-Host 'Using a self-signed TEST certificate: signatures are not trusted outside this runner.'
} elseif ($Mode -eq 'pfx') {
    if (-not $env:CODESIGN_PFX) { throw 'Secret CODESIGN_PFX (base64) is not set' }
    $password = $env:CODESIGN_PFX_PASSWORD
    $pfx = Join-Path $signDir 'sign.pfx'
    [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:CODESIGN_PFX.Trim()))
    Write-Host 'Using the code signing certificate from repository secrets.'
} else {
    if (-not $extraArgs) { throw 'Secret CODESIGN_SIGNTOOL_ARGS is not set' }
    Write-Host 'Using the code signing key installed in a certificate store on the runner.'
}

# Probe: one small file must be signed, under the expected certificate, before
# the build starts. The probe is compiled here so that it is unsigned to begin
# with (a copy of a Windows component would carry a valid catalog signature).
$probe = Join-Path $signDir 'probe.dll'
Add-Type -TypeDefinition 'public class GoOfficeSigningProbe { }' -OutputAssembly $probe | Out-Null
$expectedThumbprint = ''
if ($pfx) {
    $probeCert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($pfx, $password)
    $expectedThumbprint = $probeCert.Thumbprint
}
$probeArgs = @('sign', '/fd', 'SHA256', '/td', 'SHA256', '/tr', $timestampUrl)
if ($extraArgs) {
    $probeArgs += $extraArgs -split '\s+'
} else {
    $probeArgs += @('/f', $pfx, '/p', $password)
}
& $signtool @probeArgs $probe | Out-Null
if ($LASTEXITCODE -ne 0) { throw "signtool failed to sign the probe file (exit $LASTEXITCODE)" }
$probeState = Get-AuthenticodeSignature -LiteralPath $probe
if ($probeState.Status -ne 'Valid') {
    throw "probe signature is '$($probeState.Status)': $($probeState.StatusMessage)"
}
if ($expectedThumbprint -and $probeState.SignerCertificate.Thumbprint -ne $expectedThumbprint) {
    throw "the probe was signed by '$($probeState.SignerCertificate.Subject)', not by the configured certificate"
}
Remove-Item $probe -Force

# PFXFILE ends up in a shell recipe, hence forward slashes.
$fwd = $signDir.Replace('\', '/')
$lines = @(
    'GOOFFICE_SIGNING_ACTIVE=1'
    "GOOFFICE_SIGN_DIR=$signDir"
    "SIGNTOOL=$signtool sign"
    "SIGNTOOL_ARGS=$extraArgs"
    "TIMESTAMPURL=$timestampUrl"
    'SIGNTOOL_MAX_FILES=25'
)
if ($pfx) {
    $lines += "PFXFILE=$fwd/$(Split-Path $pfx -Leaf)"
    $lines += "PFXPASSWORD=$password"
}
[IO.File]::AppendAllText($env:GITHUB_ENV, (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))

Write-Host "Code signing ready ($Mode mode): $($probeState.SignerCertificate.Subject)"
