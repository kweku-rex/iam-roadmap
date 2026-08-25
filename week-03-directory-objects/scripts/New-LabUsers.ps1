<#
.SYNOPSIS
    Bulk-create the Northwind Logistics fictional org from CSV.

.DESCRIPTION
    Reads data/seed-users.csv and creates each user with New-MgUser.

    UsageLocation is set at creation time, not afterwards. Licences cannot be
    assigned to a user without one, and discovering that later means touching
    every object a second time.

    Generated passwords are written to out/ (gitignored). They are never
    printed to the console, where they would land in shell history and
    screenshots.

.EXAMPLE
    Connect-MgGraph -Scopes 'User.ReadWrite.All' -NoWelcome
    ./New-LabUsers.ps1 -TenantDomain 'yourlab.onmicrosoft.com'
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$TenantDomain,

    [string]$CsvPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'data/seed-users.csv'),

    [string]$UsageLocation = 'NL'
)

$ErrorActionPreference = 'Stop'

# --- guard: are we connected, and as what? --------------------------------
$ctx = Get-MgContext
if (-not $ctx) {
    throw "Not connected. Run: Connect-MgGraph -Scopes 'User.ReadWrite.All' -NoWelcome"
}
Write-Host "Connected as $($ctx.Account) [$($ctx.AuthType)] to tenant $($ctx.TenantId)"

if ($TenantDomain -notmatch '^[a-z0-9-]+\.(onmicrosoft\.com|[a-z.]+)$') {
    Write-Warning "TenantDomain '$TenantDomain' looks unusual — check it before continuing."
}

$outDir = Join-Path (Split-Path $PSScriptRoot -Parent) 'out'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
$secretFile = Join-Path $outDir 'lab-user-passwords.csv'

$seed    = Import-Csv -Path $CsvPath
$created = [System.Collections.Generic.List[object]]::new()
$skipped = 0

function New-LabPassword {
    # 20 chars from a set with no ambiguous glyphs (0/O, 1/l/I).
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%^&*'
    -join (1..20 | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
}

foreach ($row in $seed) {
    $upn = "$($row.MailNickname)@$TenantDomain"

    $existing = Get-MgUser -Filter "userPrincipalName eq '$upn'" -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Host "  skip   $upn (already exists)"
        $skipped++
        continue
    }

    $password = New-LabPassword
    $params = @{
        DisplayName       = $row.DisplayName
        UserPrincipalName = $upn
        MailNickname      = $row.MailNickname
        Department        = $row.Department
        JobTitle          = $row.JobTitle
        City              = $row.City
        UsageLocation     = $UsageLocation      # set NOW, not later
        AccountEnabled    = $true
        PasswordProfile   = @{
            Password                             = $password
            ForceChangePasswordNextSignIn        = $true
            ForceChangePasswordNextSignInWithMfa = $false
        }
    }

    if ($PSCmdlet.ShouldProcess($upn, 'Create user')) {
        try {
            $user = New-MgUser -BodyParameter $params
            Write-Host "  create $upn  [$($row.Department)]"
            $created.Add([pscustomobject]@{
                DisplayName       = $user.DisplayName
                UserPrincipalName = $user.UserPrincipalName
                ObjectId          = $user.Id
                Department        = $row.Department
                Password          = $password
            })
        }
        catch {
            Write-Warning "  FAILED $upn : $($_.Exception.Message)"
        }
    }
}

if ($created.Count -gt 0) {
    $created | Export-Csv -Path $secretFile -NoTypeInformation
    Write-Host ''
    Write-Host "Created $($created.Count) users, skipped $skipped."
    Write-Host "Passwords written to out/lab-user-passwords.csv (gitignored)."
    Write-Host 'Move them to a password manager and delete that file when done.'
} else {
    Write-Host ''
    Write-Host "Created 0 users, skipped $skipped."
}
