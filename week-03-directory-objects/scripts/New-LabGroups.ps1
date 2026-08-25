<#
.SYNOPSIS
    Create one assigned and one dynamic security group, and assign a directory role.

.DESCRIPTION
    Demonstrates the three ways access gets attached to a person in Entra ID:
      1. Assigned group   — membership is a deliberate act, audited, slow to drift
      2. Dynamic group    — membership is a consequence of an attribute (P1+)
      3. Directory role   — permission over the directory itself

    LICENSING: dynamic membership requires Microsoft Entra ID P1 or higher.
    Without it the group is created but the rule NEVER PROCESSES — no error,
    no members, no warning. That silent failure is the single most common
    "my dynamic group is broken" support case.

.EXAMPLE
    Connect-MgGraph -Scopes 'Group.ReadWrite.All','RoleManagement.ReadWrite.Directory','User.Read.All' -NoWelcome
    ./New-LabGroups.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$AssignedGroupName = 'LAB-IT-Assigned',
    [string]$DynamicGroupName  = 'LAB-Sales-Dynamic',
    [string]$DynamicRule       = '(user.department -eq "Sales")',
    [string]$RoleToAssign      = 'Groups Administrator',
    [string]$RoleAssigneeUpn
)

$ErrorActionPreference = 'Stop'

$ctx = Get-MgContext
if (-not $ctx) { throw 'Not connected. Run Connect-MgGraph first.' }
Write-Host "Connected as $($ctx.Account) [$($ctx.AuthType)]"

# --- 1. assigned group -----------------------------------------------------
$assigned = Get-MgGroup -Filter "displayName eq '$AssignedGroupName'" -ErrorAction SilentlyContinue
if ($assigned) {
    Write-Host "  exists  $AssignedGroupName"
} elseif ($PSCmdlet.ShouldProcess($AssignedGroupName, 'Create assigned group')) {
    $assigned = New-MgGroup -DisplayName $AssignedGroupName `
                            -MailNickname $AssignedGroupName `
                            -MailEnabled:$false `
                            -SecurityEnabled
    Write-Host "  create  $AssignedGroupName  ($($assigned.Id))"
}

# --- 2. dynamic group ------------------------------------------------------
$dynamic = Get-MgGroup -Filter "displayName eq '$DynamicGroupName'" -ErrorAction SilentlyContinue
if ($dynamic) {
    Write-Host "  exists  $DynamicGroupName"
} elseif ($PSCmdlet.ShouldProcess($DynamicGroupName, 'Create dynamic group')) {
    $dynamic = New-MgGroup -DisplayName $DynamicGroupName `
                           -MailNickname $DynamicGroupName `
                           -MailEnabled:$false `
                           -SecurityEnabled `
                           -GroupTypes 'DynamicMembership' `
                           -MembershipRule $DynamicRule `
                           -MembershipRuleProcessingState 'On'
    Write-Host "  create  $DynamicGroupName  ($($dynamic.Id))"
    Write-Host "          rule: $DynamicRule"
}

# --- 3. directory role -----------------------------------------------------
if ($RoleAssigneeUpn) {
    if (-not (Get-Command Get-MgRoleManagementDirectoryRoleDefinition -ErrorAction SilentlyContinue)) {
        throw @'
Role assignment needs the governance module, which is separate from DirectoryManagement.

    Install-Module Microsoft.Graph.Identity.Governance -Scope CurrentUser -Force

The roleManagement/directory API (unifiedRoleAssignment) lives there, not in
Microsoft.Graph.Identity.DirectoryManagement. It is the modern API and the one
PIM builds on, which is why this script uses it rather than the older
directoryRoles cmdlets.
'@
    }
    $principal = Get-MgUser -Filter "userPrincipalName eq '$RoleAssigneeUpn'"
    $roleDef   = Get-MgRoleManagementDirectoryRoleDefinition -Filter "displayName eq '$RoleToAssign'"

    if (-not $roleDef)   { throw "Role '$RoleToAssign' not found." }
    if (-not $principal) { throw "User '$RoleAssigneeUpn' not found." }

    if ($PSCmdlet.ShouldProcess($RoleAssigneeUpn, "Assign '$RoleToAssign'")) {
        New-MgRoleManagementDirectoryRoleAssignment `
            -RoleDefinitionId $roleDef.Id `
            -PrincipalId      $principal.Id `
            -DirectoryScopeId '/' | Out-Null
        Write-Host "  assign  $RoleToAssign -> $RoleAssigneeUpn"
    }
} else {
    Write-Host '  skip    role assignment (pass -RoleAssigneeUpn to enable)'
}

# --- 4. verify -------------------------------------------------------------
Write-Host ''
Write-Host 'Dynamic membership can take several minutes to evaluate.'
Write-Host 'Check with:'
Write-Host "  Get-MgGroupMember -GroupId $($dynamic.Id) | ForEach-Object { `$_.AdditionalProperties.displayName }"
Write-Host ''
Write-Host 'If it stays empty for more than ~15 minutes, check in this order:'
Write-Host '  1. Is Entra ID P1/P2 still active? (an expired trial fails silently)'
Write-Host '  2. Do any users actually have that department value? Case matters.'
Write-Host '  3. MembershipRuleProcessingState — is it On, or Paused?'
