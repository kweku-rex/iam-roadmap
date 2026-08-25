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
try {
    if ($PfxPath) {
        if (-not (Test-Path $PfxPath)) { throw "Certificate not found at $PfxPath" }
        $cert = Get-PfxCertificate -FilePath $PfxPath
        Write-Host "Presenting certificate : $($cert.Thumbprint)"
        Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -Certificate $cert -NoWelcome -ErrorAction Stop
    }
    elseif ($CertificateThumbprint) {
        Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -CertificateThumbprint $CertificateThumbprint -NoWelcome -ErrorAction Stop
    }
    else {
        throw 'Pass either -PfxPath (macOS/Linux) or -CertificateThumbprint (Windows).'
    }
}
catch {
    $detail = $_.Exception.InnerException.Message
    if (-not $detail) { $detail = $_.Exception.Message }

    Write-Host ''
    Write-Host 'AUTHENTICATION FAILED' -ForegroundColor Red
    Write-Host $detail
    Write-Host ''

    switch -Regex ($detail) {
        'AADSTS700027' {
            Write-Host 'AADSTS700027 - Entra does not hold this certificate for this app.' -ForegroundColor Yellow
            Write-Host 'Upload the .cer under App registrations > your app > Certificates & secrets'
            Write-Host '> Certificates tab, then confirm the thumbprint printed above appears in that table.'
        }
        'AADSTS700016|AADSTS90002' {
            Write-Host 'The client ID or tenant ID does not resolve. Check both on the app Overview page.' -ForegroundColor Yellow
        }
        'AADSTS7000215' {
            Write-Host 'Entra expected a client secret rather than a certificate for this app.' -ForegroundColor Yellow
        }
        'AADSTS9002346' {
            Write-Host 'AADSTS9002346 - this app registration is scoped to personal Microsoft accounts.' -ForegroundColor Yellow
            Write-Host 'signInAudience decides who can ever get a token for the app. A consumer-scoped'
            Write-Host 'app has no organisational directory behind it, so it cannot hold application'
            Write-Host 'permissions over your users. Set Supported account types to single-tenant under'
            Write-Host 'Authentication, or delete and recreate the registration with the right type.'
        }
        default {
            Write-Host 'No known AADSTS code matched - read the message above for the reason.' -ForegroundColor Yellow
        }
    }
    throw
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

try {
    $users = Get-MgUser -All -Property @(
        'id','displayName','userPrincipalName','department','jobTitle',
        'accountEnabled','createdDateTime','signInActivity'
    ) -ErrorAction Stop
}
catch {
    Write-Host ''
    Write-Host 'AUTHORIZATION FAILED' -ForegroundColor Red
    Write-Host $_.Exception.Message
    Write-Host ''
    if ($_.Exception.Message -match 'Authorization_RequestDenied|Forbidden|403') {
        Write-Host 'The app authenticated but is not permitted to read users.' -ForegroundColor Yellow
        Write-Host ''
        Write-Host 'On the app registration you need three APPLICATION permissions (not'
        Write-Host 'delegated), each showing "Granted for <tenant>":'
        Write-Host '    User.Read.All'
        Write-Host '    GroupMember.Read.All'
        Write-Host '    AuditLog.Read.All'
        Write-Host ''
        Write-Host 'An empty Scopes line above is the tell - app-only lists granted app roles there.'
    }
    Write-Host ''
    Write-Host 'No report written. An empty report is worse than none: a zero-row access review'
    Write-Host 'reads as a clean bill of health when it actually means you could not read anything.'
    Disconnect-MgGraph | Out-Null
    throw
}

if (-not $users -or @($users).Count -eq 0) {
    Disconnect-MgGraph | Out-Null
    throw 'Query returned zero users. Refusing to write an empty report.'
}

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
