# Run in an elevated PowerShell session on the isolated Windows lab VM.
$ErrorActionPreference = 'Stop'
$LabSubnet = '192.168.56.0/24'

Write-Host '[1/4] Enabling audit of failed logon attempts...'
& auditpol.exe /set /subcategory:'Logon' /failure:enable /success:enable
if ($LASTEXITCODE -ne 0) {
    throw 'auditpol failed. Confirm this is an English Windows installation and run PowerShell as Administrator.'
}

Write-Host '[2/4] Creating/updating the non-admin soclab test account...'
$SecurePassword = Read-Host 'Enter a unique disposable password for soclab (do not reuse a real password)' -AsSecureString
$Existing = Get-LocalUser -Name 'soclab' -ErrorAction SilentlyContinue
if ($null -eq $Existing) {
    New-LocalUser -Name 'soclab' -Password $SecurePassword -Description 'Disposable SOC home-lab test account' -PasswordNeverExpires | Out-Null
} else {
    Set-LocalUser -Name 'soclab' -Password $SecurePassword
    Enable-LocalUser -Name 'soclab'
}

Write-Host '[3/4] Enabling the SMB server for host-only lab authentication tests...'
Set-Service -Name LanmanServer -StartupType Automatic
Start-Service -Name LanmanServer
$RuleName = 'SOC Lab SMB Host-only'
if (-not (Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName $RuleName -Direction Inbound -Action Allow -Protocol TCP -LocalPort 445 -RemoteAddress $LabSubnet -Profile Private | Out-Null
}

Write-Host '[4/4] Current network profiles:'
Get-NetConnectionProfile | Format-Table InterfaceAlias, NetworkCategory, IPv4Connectivity -AutoSize

Write-Host ''
Write-Host 'Done. Confirm the host-only adapter is on the Private profile and the VM IP is 192.168.56.30.'
Write-Host 'Expected evidence: Security Event ID 4625 for failed remote logons.'
Write-Host 'Install the Wazuh agent from the Wazuh dashboard and verify that the agent is Active.'
