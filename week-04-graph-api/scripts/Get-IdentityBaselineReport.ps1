<#
.SYNOPSIS
    Unattended identity baseline report — app-only, certificate authentication.

.DESCRIPTION
    Runs with NO signed-in user. Exports every user with their department,
    enabled state, group memberships and last interactive sign-in.

    Permissions required on the app registration (application, not delegated):
        User.Read.All          enumerate users
        GroupMember.Read.All   resolve memberships
        AuditLog.Read.All      read signInActivity

    signInActivity requires Microsoft Entra ID P1 or higher. On the free tier
    the property comes back null rather than raising an error — the report will
    look like nobody has ever signed in.

.EXAMPLE
    Disconnect-MgGraph
    ./Get-IdentityBaselineReport.ps1 -ClientId <CLIENT_ID> -TenantId <TENANT_ID> -PfxPath ./out/GraphAutomation.pfx
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ClientId,
    [Parameter(Mandatory)][string]$TenantId,

    # macOS / Linux: path to the .pfx produced by New-GraphAutomationCert.sh
    [string]$PfxPath,

    # Windows: thumbprint of a cert in Cert:\CurrentUser\My
    [string]$CertificateThumbprint,

    [string]$OutputPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'out/identity-baseline.csv')
)

$ErrorActionPreference = 'Stop'

# --- connect ---------------------------------------------------------------
if ($PfxPath) {
    if (-not (Test-Path $PfxPath)) { throw "Certificate not found at $PfxPath" }
    $cert = Get-PfxCertificate -FilePath $PfxPath
    Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -Certificate $cert -NoWelcome
}
elseif ($CertificateThumbprint) {
    Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -CertificateThumbprint $CertificateThumbprint -NoWelcome
}
else {
    throw 'Pass either -PfxPath (macOS/Linux) or -CertificateThumbprint (Windows).'
}

# --- prove it is app-only --------------------------------------------------
$ctx = Get-MgContext
Write-Host "AuthType : $($ctx.AuthType)"
Write-Host "AppName  : $($ctx.AppName)"
Write-Host "Scopes   : $($ctx.Scopes -join ', ')"

if ($ctx.AuthType -ne 'AppOnly') {
    throw @'
Connected as Delegated, not AppOnly.

You are still signed in interactively. Run Disconnect-MgGraph and try again.
The whole point of this script is that it works with nobody present, so a
Delegated context means it has not actually been proven.
'@
}

# --- collect ---------------------------------------------------------------
Write-Host ''
Write-Host 'Reading users...'

$users = Get-MgUser -All -Property @(
    'id','displayName','userPrincipalName','department','jobTitle',
    'accountEnabled','createdDateTime','signInActivity'
)

Write-Host "  $($users.Count) users"
Write-Host 'Resolving group membership...'

$report = foreach ($u in $users) {
    $groups = try {
        (Get-MgUserMemberOf -UserId $u.Id -All).AdditionalProperties.displayName |
            Where-Object { $_ } | Sort-Object
    } catch {
        Write-Warning "  membership lookup failed for $($u.UserPrincipalName): $($_.Exception.Message)"
        @()
    }

    [pscustomobject]@{
        DisplayName       = $u.DisplayName
        UserPrincipalName = $u.UserPrincipalName
        Department        = $u.Department
        JobTitle          = $u.JobTitle
        AccountEnabled    = $u.AccountEnabled
        CreatedDateTime   = $u.CreatedDateTime
        LastSignIn        = $u.SignInActivity.LastSignInDateTime
        GroupCount        = @($groups).Count
        Groups            = ($groups -join '; ')
    }
}

# --- write -----------------------------------------------------------------
New-Item -ItemType Directory -Path (Split-Path $OutputPath -Parent) -Force | Out-Null
$report | Sort-Object Department, DisplayName | Export-Csv -Path $OutputPath -NoTypeInformation

Write-Host ''
Write-Host "Report written to $OutputPath"

# --- observations worth noting in the journal ------------------------------
$never    = @($report | Where-Object { -not $_.LastSignIn }).Count
$disabled = @($report | Where-Object { -not $_.AccountEnabled }).Count
$orphans  = @($report | Where-Object { $_.GroupCount -eq 0 }).Count

Write-Host ''
Write-Host 'Baseline observations:'
Write-Host "  never signed in     : $never"
Write-Host "  disabled but present: $disabled"
Write-Host "  in no groups        : $orphans"
Write-Host ''
Write-Host 'In a real tenant these three numbers are where an access review starts.'

Disconnect-MgGraph | Out-Null
