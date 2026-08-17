<#
.SYNOPSIS
    Reach IPv4-only sites on a network with working IPv6 but broken IPv4.

.DESCRIPTION
    Points your network adapter at public DNS64 servers (nat64.net). IPv4-only hosts
    (github.com, app.slack.com, clickup, x.com) get a synthesized IPv6 address that a
    public NAT64 gateway relays to the real IPv4 host. Dual-stack hosts are unaffected:
    the resolver returns their real AAAA and traffic goes direct.

    Must be run from an elevated PowerShell ("Run as administrator") for on/off.

.PARAMETER Action
    on      enable the workaround
    off     restore the network's own DNS
    status  show current state and reachability (default)

.EXAMPLE
    .\nat64.ps1 status
    .\nat64.ps1 on
    .\nat64.ps1 off

.NOTES
    nat64.net is a free, best-effort, third-party service. HTTPS/SSH stay encrypted end
    to end, but the operator sees which IPv4 hosts you reach, and DNS queries go to them
    in the clear. Turn it off when you leave the network.
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('on', 'off', 'status')]
    [string]$Action = 'status'
)

$ErrorActionPreference = 'Stop'

# Two independent operators: level66.services (German anycast) first, nat64.net second,
# so a single operator going down does not take you with it. There is no large-scale
# official public NAT64 service — see "Choosing a provider" in the README, and the
# provider list at https://nat64.xyz. For anything you depend on, run your own translator.
$Dns64Resolvers  = @('2001:67c:2960::64', '2a00:1098:2b::1')

$V4OnlyHost      = 'github.com'      # no AAAA — only reachable via NAT64 on a broken-v4 network
$DualStackHost   = 'www.google.com'  # has AAAA — should always work, and go direct

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-Admin {
    if (-not (Test-Admin)) {
        throw "This action needs administrator rights. Right-click PowerShell and choose 'Run as administrator'."
    }
}

# The adapter carrying the default route — prefer IPv6, since that is the path that works.
function Get-ActiveAdapter {
    $route = Get-NetRoute -DestinationPrefix '::/0' -ErrorAction SilentlyContinue |
             Sort-Object RouteMetric | Select-Object -First 1
    if (-not $route) {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
                 Sort-Object RouteMetric | Select-Object -First 1
    }
    if (-not $route) { throw "Could not determine the default-route adapter." }

    Get-NetAdapter -InterfaceIndex $route.InterfaceIndex
}

function Get-CurrentServers {
    param($Adapter)
    (Get-DnsClientServerAddress -InterfaceIndex $Adapter.InterfaceIndex -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty ServerAddresses) -as [string[]]
}

function Test-Site {
    param([string]$HostName)
    try {
        $r = Invoke-WebRequest -Uri "https://$HostName" -Method Head -TimeoutSec 10 `
                               -UseBasicParsing -ErrorAction Stop
        "{0,-18} ok (http {1})" -f $HostName, [int]$r.StatusCode | Write-Host
        return $true
    } catch {
        # A 3xx/4xx still proves the connection worked; only a transport failure counts as down.
        $status = $_.Exception.Response.StatusCode.value__
        if ($status) {
            "{0,-18} ok (http {1})" -f $HostName, $status | Write-Host
            return $true
        }
        "{0,-18} UNREACHABLE" -f $HostName | Write-Host
        return $false
    }
}

function Invoke-On {
    Assert-Admin
    $a = Get-ActiveAdapter
    Write-Host "Setting DNS on `"$($a.Name)`"..."

    Set-DnsClientServerAddress -InterfaceIndex $a.InterfaceIndex -ServerAddresses $Dns64Resolvers
    Clear-DnsClientCache

    Write-Host "`nResolvers: $($Dns64Resolvers -join ' ')`n"
    if (-not (Test-Site $V4OnlyHost)) {
        Write-Host "  (if this fails, the NAT64 gateway may be down — try '.\nat64.ps1 off')"
    }
    Test-Site $DualStackHost | Out-Null

    Write-Host @"

Browsers with DNS-over-HTTPS in strict mode bypass the system resolver and will
still fail. Edge: edge://settings/privacy -> "Use secure DNS" -> off.
Chrome: chrome://settings/security -> "Use secure DNS" -> off.

If IPv4-only sites still fail, DHCP-provided IPv4 DNS servers may be answering
first. Uncheck "Internet Protocol Version 4 (TCP/IPv4)" on this adapter, or run:
  Set-NetIPInterface -InterfaceIndex $($a.InterfaceIndex) -AddressFamily IPv4 -Dhcp Disabled
"@
}

function Invoke-Off {
    Assert-Admin
    $a = Get-ActiveAdapter
    Write-Host "Restoring DHCP-provided DNS on `"$($a.Name)`"..."

    Set-DnsClientServerAddress -InterfaceIndex $a.InterfaceIndex -ResetServerAddresses
    Clear-DnsClientCache

    Write-Host ""
    Test-Site $DualStackHost | Out-Null
    if (-not (Test-Site $V4OnlyHost)) {
        Write-Host "  (expected while IPv4 is still broken on this network)"
    }

    Write-Host "`nRe-enable `"Use secure DNS`" in your browser if you turned it off."
}

function Invoke-Status {
    $a = Get-ActiveAdapter
    $servers = Get-CurrentServers -Adapter $a
    $on = $false
    foreach ($r in $Dns64Resolvers) { if ($servers -contains $r) { $on = $true; break } }

    $resolved = try {
        (Resolve-DnsName -Name $V4OnlyHost -ErrorAction Stop |
            Where-Object { $_.IPAddress } | Select-Object -First 1).IPAddress
    } catch { '-' }

    "System:     Windows (Set-DnsClientServerAddress)"          | Write-Host
    "Target:     $($a.Name) (index $($a.InterfaceIndex))"       | Write-Host
    if ($servers) { "DNS:        $($servers -join ' ')" | Write-Host }
    else          { "DNS:        network-provided"      | Write-Host }
    "Workaround: $(if ($on) { 'ON' } else { 'OFF' })"           | Write-Host
    "Resolved:   $V4OnlyHost -> $resolved"                      | Write-Host

    Write-Host "`nReachability:"
    Test-Site $DualStackHost | Out-Null
    Test-Site $V4OnlyHost    | Out-Null
}

switch ($Action) {
    'on'     { Invoke-On }
    'off'    { Invoke-Off }
    'status' { Invoke-Status }
}
