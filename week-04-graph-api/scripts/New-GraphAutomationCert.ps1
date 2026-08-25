<#
.SYNOPSIS
    Windows-only: create a self-signed certificate for Graph app-only auth.
.DESCRIPTION
    On macOS or Linux use New-GraphAutomationCert.sh instead — the
    Cert:\CurrentUser\My store does not exist outside Windows.
#>
[CmdletBinding()]
param(
    [string]$Subject = 'GraphAutomation',
    [int]$ValidDays  = 365
)

if (-not $IsWindows) {
    throw 'This script is Windows-only. On macOS/Linux run New-GraphAutomationCert.sh.'
}

$outDir = Join-Path (Split-Path $PSScriptRoot -Parent) 'out'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$cert = New-SelfSignedCertificate `
    -Subject           "CN=$Subject" `
    -CertStoreLocation 'Cert:\CurrentUser\My' `
    -KeyExportPolicy   Exportable `
    -KeySpec           Signature `
    -KeyLength         2048 `
    -KeyAlgorithm      RSA `
    -HashAlgorithm     SHA256 `
    -NotAfter          (Get-Date).AddDays($ValidDays)

$cerPath = Join-Path $outDir "$Subject.cer"
Export-Certificate -Cert $cert -FilePath $cerPath | Out-Null

Write-Host ''
Write-Host "Certificate created in Cert:\CurrentUser\My"
Write-Host "  Thumbprint : $($cert.Thumbprint)"
Write-Host "  Public key : $cerPath   <- upload this to the app registration"
Write-Host ''
Write-Host 'Connect with:'
Write-Host "  Connect-MgGraph -ClientId <CLIENT_ID> -TenantId <TENANT_ID> ``"
Write-Host "                  -CertificateThumbprint $($cert.Thumbprint)"
