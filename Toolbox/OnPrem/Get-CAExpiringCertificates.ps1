<#
.SYNOPSIS
    Lists the certificates an AD CS certification authority issued that expire soon, and flags
    the ones that nobody renewed.

.DESCRIPTION
    Autoenrollment renews user and computer certificates by itself. Everything else - web servers,
    appliances, certificates requested with certreq or the web pages - expires silently unless
    somebody looks. This script reads the CA database and writes one CSV row per issued, unrevoked
    certificate that expires within -Days days.

    Status
      Renewed        A newer certificate with the same template and the same common name exists
                     that expires later. Usually autoenrollment - nothing to do.
      Expires soon   No newer certificate found. Somebody has to act.

    The script reads the database with certutil -view. It runs on the CA itself, or anywhere with
    -CAConfig and the right to read the CA database (CA administrator or certificate manager).
    Nothing is changed.

.PARAMETER Days
    Certificates that expire within this many days are listed. Default 30.

.PARAMETER CAConfig
    The CA in the form "Server\CA name", for example "SUBCA.smart.etc\SubCA". Default: the CA
    on this computer.

.PARAMETER Template
    Only certificates of these template names (not display names), for example "WebServerv4".
    Version 2+ templates are stored as OID in the CA database; the script translates them with the
    templates in Active Directory.

.PARAMETER OutputFolder
    Folder for the CSV file. Default: the current folder.

.EXAMPLE
    .\Get-CAExpiringCertificates.ps1

.EXAMPLE
    .\Get-CAExpiringCertificates.ps1 -Days 60 -Template WebServerv4 -CAConfig "SUBCA.smart.etc\SubCA"

.NOTES
    Version : 1.0 (draft, 2026-12-04)
    Requires: Windows PowerShell 5.1 or PowerShell 7, certutil.exe
    Rights  : Read access to the CA database
#>
param(
    [int] $Days = 30,
    [string] $CAConfig,
    [string[]] $Template,
    [string] $OutputFolder = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'

if (-not $CAConfig) {
    $name = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' -ErrorAction SilentlyContinue).Active
    if (-not $name) { throw 'No CA on this computer. Use -CAConfig "Server\CA name".' }
    $CAConfig = "$([System.Net.Dns]::GetHostByName($env:COMPUTERNAME).HostName)\$name"
}

$columns = 'RequestID,RequesterName,CommonName,CertificateTemplate,NotBefore,NotAfter,SerialNumber'

function Read-CADatabase([string] $Restrict) {
    # certutil writes CSV with a header line; Disposition 20 = issued (not revoked, not pending)
    $tmp = [System.IO.Path]::GetTempFileName()
    try {
        & certutil.exe -config $CAConfig -view -restrict $Restrict -out $columns csv > $tmp
        if ($LASTEXITCODE -ne 0) { throw "certutil -view failed for $CAConfig ($LASTEXITCODE)." }
        Import-Csv $tmp
    }
    finally { Remove-Item $tmp -ErrorAction SilentlyContinue }
}

Write-Host "Reading $CAConfig ..." -ForegroundColor Cyan
# now+dd:hh - certutil's relative date syntax
$expiring = Read-CADatabase "Disposition=20,NotAfter>=now,NotAfter<=now+$($Days):00"
# All issued certificates valid beyond the window - candidates for "renewed"
$later = Read-CADatabase "Disposition=20,NotAfter>now+$($Days):00"

# certutil column headers are localized - map them by position
function Normalize($rows) {
    foreach ($r in $rows) {
        $v = @($r.PSObject.Properties.Value)
        [pscustomobject]@{
            RequestId = $v[0]; Requester = $v[1]; CommonName = $v[2]; Template = $v[3]
            NotBefore = $v[4]; NotAfter = $v[5]; SerialNumber = ($v[6] -replace ' ', '')
        }
    }
}
$expiring = @(Normalize $expiring)
$later = @(Normalize $later)

# Version 2+ templates appear in the database as OID - translate them to template names from AD
$oidToName = @{}
try {
    $config = ([ADSI]'LDAP://RootDSE').configurationNamingContext
    $searcher = [ADSISearcher]"(objectClass=pKICertificateTemplate)"
    $searcher.SearchRoot = [ADSI]"LDAP://CN=Certificate Templates,CN=Public Key Services,CN=Services,$config"
    [void]$searcher.PropertiesToLoad.AddRange(@('cn', 'mspki-cert-template-oid'))
    foreach ($t in $searcher.FindAll()) {
        $oid = "$($t.Properties['mspki-cert-template-oid'])"
        if ($oid) { $oidToName[$oid] = "$($t.Properties['cn'])" }
    }
}
catch { Write-Warning 'Could not read the templates from Active Directory - template OIDs stay as they are.' }
foreach ($c in @($expiring) + @($later)) {
    $oid = ($c.Template -split '\s')[0]
    if ($oidToName.ContainsKey($oid)) { $c.Template = $oidToName[$oid] }
    elseif ($c.Template -match '^[\d\.]+\s+(\S.*)$') { $c.Template = $Matches[1] }   # "OID Name" without AD
}

if ($Template) {
    $expiring = @($expiring | Where-Object { $t = $_.Template; $Template | Where-Object { $t -like "*$_*" } })
}

$report = foreach ($c in $expiring) {
    $renewed = $later | Where-Object { $_.CommonName -eq $c.CommonName -and $_.Template -eq $c.Template } | Select-Object -First 1
    [pscustomobject]@{
        Status       = if ($renewed) { 'Renewed' } else { 'Expires soon' }
        CommonName   = $c.CommonName
        Requester    = $c.Requester
        Template     = $c.Template
        NotAfter     = $c.NotAfter
        SerialNumber = $c.SerialNumber
        RequestId    = $c.RequestId
        RenewedBy    = if ($renewed) { $renewed.SerialNumber } else { '' }
    }
}

$file = Join-Path $OutputFolder ("CA-ExpiringCertificates-{0}.csv" -f (Get-Date -Format 'yyyyMMdd-HHmm'))
$report | Export-Csv $file -Delimiter ';' -NoTypeInformation -Encoding UTF8

$open = @($report | Where-Object Status -eq 'Expires soon')
$report | Sort-Object Status, NotAfter | Format-Table Status, CommonName, Template, NotAfter, Requester -AutoSize
Write-Host ("{0} certificates expire within {1} days, {2} of them without a successor. Report: {3}" -f @($report).Count, $Days, $open.Count, $file) -ForegroundColor $(if ($open.Count) { 'Yellow' } else { 'Green' })
if ($open.Count) { exit 1 }
exit 0
