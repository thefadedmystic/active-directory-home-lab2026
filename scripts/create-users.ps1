# create-users.ps1
# Builds the lab's OUs, security groups, and users in the lab.local domain.
# Run this on the domain controller (DC101) in an elevated PowerShell window.

$base = "DC=lab,DC=local"

# Organizational Units
New-ADOrganizationalUnit -Name "Lab Users" -Path $base
New-ADOrganizationalUnit -Name "Lab Computers" -Path $base

foreach ($dept in "IT","HR","Sales") {
    New-ADOrganizationalUnit -Name $dept -Path "OU=Lab Users,$base"
    New-ADGroup -Name "$dept-Staff" -GroupScope Global -GroupCategory Security -Path "OU=$dept,OU=Lab Users,$base"
}

# Users
$pw = Read-Host "Password for new users" -AsSecureString
$users = @(
    @{First="Alex";   Last="Lee";   Sam="alee";   Dept="IT"},
    @{First="Jordan"; Last="Smith"; Sam="jsmith"; Dept="HR"},
    @{First="Taylor"; Last="Brown"; Sam="tbrown"; Dept="HR"},
    @{First="Maria";  Last="Jones"; Sam="mjones"; Dept="Sales"},
    @{First="Chris";  Last="Diaz";  Sam="cdiaz";  Dept="Sales"}
)

foreach ($u in $users) {
    New-ADUser -Name "$($u.First) $($u.Last)" -GivenName $u.First -Surname $u.Last `
        -SamAccountName $u.Sam -UserPrincipalName "$($u.Sam)@lab.local" `
        -Department $u.Dept -Path "OU=$($u.Dept),OU=Lab Users,$base" `
        -AccountPassword $pw -Enabled $true
    Add-ADGroupMember -Identity "$($u.Dept)-Staff" -Members $u.Sam
}

# Confirm they were made
Get-ADUser -Filter * -SearchBase "OU=Lab Users,$base" | Select Name, SamAccountName
