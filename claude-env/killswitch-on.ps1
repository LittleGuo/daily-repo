#Requires -RunAsAdministrator
# Kill switch v3: default-deny outbound, allow the REAL Clash binaries discovered at runtime.
# Self-verifies before and after; auto-reverts on failure.
$ErrorActionPreference = 'Stop'

$tun      = 'Mihomo'
$vergeDir = 'C:\Program Files\Clash Verge'
$svcDir   = 'C:\ProgramData\clash-verge-service'
$fakeIp   = '198.18.0.0/16'
$probe    = 'http://127.0.0.1:7897'

function Remove-KillSwitch {
    Set-NetFirewallProfile -Name Domain,Private,Public -DefaultOutboundAction Allow
    Get-NetFirewallRule -DisplayName 'KillSwitch-*' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
}

function Test-Proxy {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $r = Invoke-WebRequest -Uri 'https://api.ip.sb/ip' -Proxy $probe -TimeoutSec 20 -UseBasicParsing
        return @{ ok = $true; detail = $r.Content.Trim() }
    } catch {
        return @{ ok = $false; detail = $_.Exception.Message }
    }
}

Write-Output '--- step 1: make sure the proxy works before we start ---'
$before = Test-Proxy
if (-not $before.ok) {
    $existing = Get-NetFirewallRule -DisplayName 'KillSwitch-*' -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Output 'Kill switch is already on (and blocking things). Removing it first...'
        Remove-KillSwitch | Out-Null
        Start-Sleep -Seconds 2
        $before = Test-Proxy
    }
}
if (-not $before.ok) {
    throw "Proxy at $probe does not work. This is NOT the firewall - fix Clash first. ($($before.detail))"
}
Write-Output ("OK - exit IP: " + $before.detail)

Write-Output '--- step 2: discover the real binaries ---'
$paths = New-Object System.Collections.Generic.HashSet[string]

# Actual running processes - this is the part that was wrong in v1.
Get-Process -ErrorAction SilentlyContinue |
    Where-Object { $_.ProcessName -match 'mihomo|clash-verge' } |
    ForEach-Object {
        try {
            if ($_.Path) { [void]$paths.Add($_.Path) }
        } catch { }
    }

# Everything shipped next to the GUI.
foreach ($dir in @($vergeDir, $svcDir)) {
    if (Test-Path $dir) {
        Get-ChildItem -Path $dir -Filter *.exe -Recurse -ErrorAction SilentlyContinue |
            ForEach-Object { [void]$paths.Add($_.FullName) }
    }
}

if ($paths.Count -eq 0) { throw 'No Clash binaries found. Is Clash Verge installed/running?' }
$paths | ForEach-Object { Write-Output ("  found: " + $_) }

Write-Output '--- step 3: create allow rules ---'
Remove-KillSwitch | Out-Null
$i = 0
foreach ($p in $paths) {
    $i++
    New-NetFirewallRule -DisplayName ("KillSwitch-Allow-Proc$i") -Direction Outbound `
        -Action Allow -Program $p -Enabled True | Out-Null
}

New-NetFirewallRule -DisplayName 'KillSwitch-Allow-FakeIP' -Direction Outbound `
    -Action Allow -RemoteAddress $fakeIp -Enabled True | Out-Null
New-NetFirewallRule -DisplayName 'KillSwitch-Allow-Tunnel' -Direction Outbound `
    -Action Allow -InterfaceAlias $tun -Enabled True -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName 'KillSwitch-Allow-LAN' -Direction Outbound `
    -Action Allow -RemoteAddress LocalSubnet -Enabled True | Out-Null

Write-Output '--- step 4: default outbound action: Block ---'
Set-NetFirewallProfile -Name Domain,Private,Public -DefaultOutboundAction Block

Write-Output '--- step 5: post-check ---'
$after = Test-Proxy
if ($after.ok) {
    Write-Output ("PASS - exit IP: " + $after.detail)
    Write-Output ''
    Write-Output 'Active and working. Now the other direction:'
    Write-Output '  turn TUN off in Clash Verge, reload an IP check page -> it should FAIL.'
} else {
    Write-Output ("FAIL - " + $after.detail)
    Write-Output 'Reverting automatically so you are not left offline...'
    Remove-KillSwitch | Out-Null
    Write-Output 'Reverted. Send this FAIL line back and the rule set gets adjusted.'
    exit 1
}
