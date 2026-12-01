<#
verify-domain-services.ps1
Active Directory Domain Services in Azure lab: client-side verification

Run on client-vm (PowerShell). Checks:
  1. The computer is joined to the expected domain
  2. The domain controller is discoverable through DNS (LDAP SRV record)
  3. The web server's A record resolves
  4. The web server accepts TCP connections on port 80
  5. The web server answers HTTP 200
  6. The default page title has been customised

Usage:   .\verify-domain-services.ps1 <domain> [webserver-hostname]
Example: .\verify-domain-services.ps1 <student-id>.MST300.com webserver-vm

Written by: Avraham Abel
#>

param(
    [Parameter(Position = 0)][string]$Domain,
    [Parameter(Position = 1)][string]$WebHost = "webserver-vm"
)

if (-not $Domain) {
    Write-Host "Usage: .\verify-domain-services.ps1 <domain> [webserver-hostname]"
    exit 2
}

$Fqdn = "$WebHost.$Domain"

$script:Pass = 0
$script:Fail = 0

function Check {
    param([string]$Name, [bool]$Ok)
    if ($Ok) { Write-Host "[ OK ]   $Name"; $script:Pass++ }
    else     { Write-Host "[FAIL]   $Name"; $script:Fail++ }
}

# --- Splash screen ---------------------------------------------------------
Write-Host ('#' * 50)
Write-Host "  Active Directory in Azure - Verification"
Write-Host "  Domain:     $Domain"
Write-Host "  Web server: $Fqdn"
Write-Host ('#' * 50)

# --- 1. Domain membership --------------------------------------------------
Write-Host "`n1. Domain membership"
$cs = Get-CimInstance Win32_ComputerSystem
Check "$($cs.Name) is joined to $Domain (found: $($cs.Domain))" ($cs.PartOfDomain -and $cs.Domain -ieq $Domain)

# --- 2. Domain controller discovery ----------------------------------------
Write-Host "`n2. Domain controller discovery"
$srv = Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$Domain" -Type SRV -ErrorAction SilentlyContinue
Check "LDAP SRV record found for $Domain" ([bool]$srv)

# --- 3. Web server DNS record ----------------------------------------------
Write-Host "`n3. Web server DNS record"
$dns = Resolve-DnsName -Name $Fqdn -Type A -ErrorAction SilentlyContinue
$ip  = ($dns | Where-Object { $_.Type -eq 'A' } | Select-Object -First 1).IPAddress
Check "$Fqdn resolves to an IP ($ip)" ([bool]$ip)

# --- 4. TCP connectivity ---------------------------------------------------
Write-Host "`n4. TCP connectivity on port 80"
$tcp = Test-NetConnection -ComputerName $Fqdn -Port 80 -WarningAction SilentlyContinue
Check "TCP 80 reachable on $Fqdn" ([bool]$tcp.TcpTestSucceeded)

# --- 5. HTTP response ------------------------------------------------------
Write-Host "`n5. HTTP response"
$status = 0
$body   = ""
try {
    $resp   = Invoke-WebRequest -Uri "http://$Fqdn" -UseBasicParsing -TimeoutSec 10
    $status = $resp.StatusCode
    $body   = $resp.Content
} catch { }
Check "HTTP GET returns 200 (got $status)" ($status -eq 200)

# --- 6. Customised page title ----------------------------------------------
Write-Host "`n6. Customised page title"
$title = ""
if ($body -match '<title>(.*?)</title>') { $title = $Matches[1] }
Check "Page title is customised (found: '$title')" ($title -and $title -ne "IIS Windows Server")

# --- Result ----------------------------------------------------------------
Write-Host "`nResult: $script:Pass passed, $script:Fail failed"
exit $script:Fail
