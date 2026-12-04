<#
.SYNOPSIS
    Lists the Microsoft Cloud PKI certification authorities of the tenant and every certificate they
    issued, with status and expiry, and flags what needs attention.

.DESCRIPTION
    The Intune admin center shows the issued certificates CA by CA, a page at a time. This script reads
    all Cloud PKI CAs (root, issuing and BYOCA issuing) and all leaf certificates of the issuing CAs,
    and writes two CSV files:

      CloudPKI-CAs-<timestamp>.csv           one row per CA: type, status, key platform, validity
      CloudPKI-Certificates-<timestamp>.csv  one row per issued certificate

    Status of a certificate (column Status)
      Active, Revoked, Expired   as reported by Cloud PKI
    Flags (column Flags)
      Expires soon      Active and the end date is within -Days days. SCEP renews certificates
                        automatically at the renewal threshold of the profile - a certificate that is
                        close to expiry and not renewed points to a device that no longer checks in.
      CA expires soon   The CA itself expires within -CADays days - plan the renewal (Cloud PKI CAs and
                        BYOCA CAs are renewed in the admin center, BYOCA with a new signed CSR).
      Software key      A CA created during a trial uses a software key, not the managed HSM.

    Every request is GET. Nothing is changed.

.PARAMETER Days
    Active certificates that expire within this many days get the flag "Expires soon". Default 30.

.PARAMETER CADays
    CAs that expire within this many days get the flag "CA expires soon". Default 365.

.PARAMETER OutputFolder
    Folder for the CSV files. Default: the current folder.

.PARAMETER TenantId
    Tenant for app-only sign-in (with -ClientId and -CertificateThumbprint), or to pick the tenant
    of an interactive sign-in.

.PARAMETER ClientId
    App registration for unattended runs. Needs the application permission
    DeviceManagementConfiguration.Read.All.

.PARAMETER CertificateThumbprint
    Certificate of that app registration in the current user's certificate store.

.EXAMPLE
    .\Get-CloudPkiCertificateReport.ps1

.EXAMPLE
    .\Get-CloudPkiCertificateReport.ps1 -Days 14 -OutputFolder C:\Reports

.NOTES
    Version : 1.0 (draft, 2026-12-04)
    Requires: Microsoft.Graph.Authentication 2.x, Windows PowerShell 5.1 or PowerShell 7
    Scopes  : DeviceManagementConfiguration.Read.All
    Role    : Intune Administrator, or an Intune role with the Cloud PKI permission "Read CAs"
    Graph   : beta - deviceManagement/cloudCertificationAuthority, .../cloudCertificationAuthorityLeafCertificate
              (property names checked against a tenant with Cloud PKI, 2026-12-04)
#>
param(
    [int] $Days = 30,
    [int] $CADays = 365,
    [string] $OutputFolder = (Get-Location).Path,
    [string] $TenantId,
    [string] $ClientId,
    [string] $CertificateThumbprint
)

$ErrorActionPreference = 'Stop'
$scopes = @('DeviceManagementConfiguration.Read.All')

if (-not (Get-Module -ListAvailable -Name Microsoft.Graph.Authentication)) {
    Install-Module Microsoft.Graph.Authentication -Scope CurrentUser -Force
}
$ctx = Get-MgContext
if ($ClientId) {
    if (-not $TenantId -or -not $CertificateThumbprint) { throw '-ClientId needs -TenantId and -CertificateThumbprint.' }
    Connect-MgGraph -TenantId $TenantId -ClientId $ClientId -CertificateThumbprint $CertificateThumbprint -NoWelcome
}
elseif (-not $ctx -or ($scopes | Where-Object { $ctx.Scopes -notcontains $_ }) -or ($TenantId -and $ctx.TenantId -ne $TenantId)) {
    # connect only when the current session lacks a scope - no new sign-in window for every run
    $connect = @{ Scopes = $scopes; NoWelcome = $true }
    if ($TenantId) { $connect.TenantId = $TenantId }
    Connect-MgGraph @connect
}

function Get-GraphAll([string] $Uri) {
    $items = New-Object System.Collections.Generic.List[object]
    while ($Uri) {
        $r = Invoke-MgGraphRequest -Method GET -Uri $Uri -OutputType PSObject
        foreach ($v in $r.value) { $items.Add($v) }
        $Uri = $r.'@odata.nextLink'
    }
    $items
}

$base = 'https://graph.microsoft.com/beta/deviceManagement/cloudCertificationAuthority'
$now = Get-Date
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'

$cas = Get-GraphAll $base
if (-not $cas) { Write-Host 'No Cloud PKI CAs in this tenant.' -ForegroundColor Yellow; return }

$caRows = foreach ($ca in $cas) {
    $end = [datetime]$ca.validityEndDateTime
    $flags = @()
    if ($end -lt $now.AddDays($CADays)) { $flags += 'CA expires soon' }
    if ($ca.keyPlatform -eq 'software') { $flags += 'Software key' }
    [pscustomobject]@{
        Name        = $ca.displayName
        CommonName  = $ca.commonName
        Type        = $ca.cloudCertificationAuthorityType
        Anchor      = if ($ca.rootCertificateCommonName) { $ca.rootCertificateCommonName } else { '' }
        Status      = $ca.certificationAuthorityStatus
        KeyPlatform = $ca.keyPlatform
        KeySize     = $ca.certificateKeySize
        Hash        = $ca.cloudCertificationAuthorityHashingAlgorithm
        ValidTo     = $end
        Flags       = $flags -join ', '
        Id          = $ca.id
    }
}

$certRows = foreach ($ca in ($cas | Where-Object { $_.cloudCertificationAuthorityType -ne 'rootCertificationAuthority' })) {
    Write-Host "Reading certificates of $($ca.displayName) ..." -ForegroundColor Cyan
    foreach ($c in (Get-GraphAll "$base/$($ca.id)/cloudCertificationAuthorityLeafCertificate")) {
        $end = if ($c.validityEndDateTime) { [datetime]$c.validityEndDateTime } else { $null }
        $flags = @()
        if ($c.certificateStatus -eq 'active' -and $end -and $end -lt $now.AddDays($Days)) { $flags += 'Expires soon' }
        [pscustomobject]@{
            CA                = $ca.displayName
            Status            = (Get-Culture).TextInfo.ToTitleCase("$($c.certificateStatus)")
            Subject           = $c.subjectName
            UserPrincipalName = $c.userPrincipalName
            DeviceName        = $c.deviceName
            Platform          = $c.devicePlatform
            ValidFrom         = $c.validityStartDateTime
            ValidTo           = $end
            RevokedOn         = $c.revocationDateTime
            SerialNumber      = $c.serialNumber
            Thumbprint        = $c.thumbprint
            Flags             = $flags -join ', '
        }
    }
}

$caFile = Join-Path $OutputFolder "CloudPKI-CAs-$stamp.csv"
$certFile = Join-Path $OutputFolder "CloudPKI-Certificates-$stamp.csv"
$caRows | Export-Csv $caFile -Delimiter ';' -NoTypeInformation -Encoding UTF8
@($certRows) | Export-Csv $certFile -Delimiter ';' -NoTypeInformation -Encoding UTF8

$caRows | Format-Table Name, Type, Status, KeyPlatform, ValidTo, Flags -AutoSize
@($certRows) | Group-Object CA, Status | Sort-Object Name | Format-Table @{ n = 'CA, status'; e = { $_.Name } }, Count -AutoSize
$soon = @($certRows | Where-Object Flags -match 'Expires soon')
if ($soon) { $soon | Format-Table Subject, UserPrincipalName, DeviceName, ValidTo -AutoSize }
Write-Host ("{0} CAs, {1} certificates, {2} active ones expire within {3} days." -f @($caRows).Count, @($certRows).Count, $soon.Count, $Days) -ForegroundColor $(if ($soon.Count) { 'Yellow' } else { 'Green' })
Write-Host "Reports: $caFile, $certFile"
