#Requires -RunAsAdministrator
# Undo killswitch-on.ps1. Default action back to Allow FIRST, then delete rules.
$ErrorActionPreference = 'Stop'

Set-NetFirewallProfile -Name Domain,Private,Public -DefaultOutboundAction Allow
Get-NetFirewallRule -DisplayName 'KillSwitch-*' -ErrorAction SilentlyContinue | Remove-NetFirewallRule

Get-NetFirewallProfile | Select-Object Name, Enabled, DefaultOutboundAction | Format-Table -AutoSize
Write-Output 'Kill switch removed.'
