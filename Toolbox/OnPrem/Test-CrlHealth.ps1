<#
.SYNOPSIS
    Checks CRLs - files or URLs - for their next update and warns before they expire.

.DESCRIPTION
    An expired CRL is one of the most common causes of a PKI outage: when the CRL of a CA runs
    out, clients can no longer prove that certificates are not revoked, and every certificate below
    that CA fails at the same time. The root CA's CRL is the classic: published twice a year from an
    offline machine, and forgotten.

    The script reads each CRL, takes thisUpdate and nextUpdate from it, and reports
      OK         More than -WarnPercent of the CRL's lifetime left.
      Warning    Less than -WarnPercent left - publish a new CRL soon.
      Expired    nextUpdate is in the past - clients reject certificates now.
      Error      The CRL couldn't be downloaded or read.

    Sources (any combination):
      -Url              HTTP URLs of CRLs, as clients download them. This is the real test.
      -Path             CRL files. Default on a CA: everything in CertSrv\CertEnroll.
      -CertificatePath  Certificates whose CRL distribution points are checked over HTTP -
                        give it a leaf certificate and the CA certificates to check a whole chain.

    The exit code is 1 when any CRL is not OK, so the script fits a scheduled task or a monitoring
    agent. Nothing is changed.

.PARAMETER Url
    One or more CRL URLs.

.PARAMETER Path
    One or more CRL files or wildcards.

.PARAMETER CertificatePath
    One or more certificate files (.cer, .crt); the HTTP URLs in their CRL Distribution Points are checked.

.PARAMETER WarnPercent
    Warn when less than this share of the CRL lifetime is left. Default 20.

.EXAMPLE
    .\Test-CrlHealth.ps1

.EXAMPLE
    .\Test-CrlHealth.ps1 -Url http://subca.smart.etc/CertEnroll/RootCA.crl, http://subca.smart.etc/CertEnroll/SubCA.crl, http://subca.smart.etc/CertEnroll/SubCA+.crl

.EXAMPLE
    .\Test-CrlHealth.ps1 -CertificatePath C:\Temp\ocsp.cer, C:\SubCA.cer

.NOTES
    Version : 1.0 (draft, 2026-12-04)
    Requires: Windows PowerShell 5.1 or PowerShell 7
#>
param(
    [string[]] $Url,
    [string[]] $Path,
    [string[]] $CertificatePath,
    [ValidateRange(1, 90)] [int] $WarnPercent = 20
)

$ErrorActionPreference = 'Stop'

# --- minimal DER reader: enough for the first fields of a CRL ----------------------------------
function Read-Tlv([byte[]] $b, [int] $pos) {
    $tag = $b[$pos]; $len = [int]$b[$pos + 1]; $hdr = 2
    if ($len -band 0x80) {
        $n = $len -band 0x7F; $len = 0
        for ($i = 0; $i -lt $n; $i++) { $len = ($len -shl 8) -bor $b[$pos + 2 + $i] }
        $hdr = 2 + $n
    }
    [pscustomobject]@{ Tag = $tag; Start = $pos; ValueStart = $pos + $hdr; Length = $len; Next = $pos + $hdr + $len }
}

function ConvertFrom-DerTime([byte[]] $b, $tlv) {
    $s = [System.Text.Encoding]::ASCII.GetString($b, $tlv.ValueStart, $tlv.Length)
    $format = if ($tlv.Tag -eq 0x17) { 'yyMMddHHmmss\Z' } else { 'yyyyMMddHHmmss\Z' }
    [datetime]::ParseExact($s, $format, [Globalization.CultureInfo]::InvariantCulture, 'AssumeUniversal,AdjustToUniversal')
}

function Read-Crl([byte[]] $b) {
    if ($b[0] -ne 0x30) {
        # PEM? strip the armour and decode
        $text = [System.Text.Encoding]::ASCII.GetString($b)
        if ($text -match '-----BEGIN X509 CRL-----(.+?)-----END X509 CRL-----') { $b = [Convert]::FromBase64String(($Matches[1] -replace '\s', '')) }
        else { throw 'Not a DER or PEM encoded CRL.' }
    }
    $outer = Read-Tlv $b 0                 # CertificateList
    $tbs = Read-Tlv $b $outer.ValueStart   # TBSCertList
    $p = $tbs.ValueStart
    $f = Read-Tlv $b $p
    if ($f.Tag -eq 0x02) { $p = $f.Next; $f = Read-Tlv $b $p }   # optional version
    $p = $f.Next                                                 # signature algorithm
    $issuer = Read-Tlv $b $p
    $issuerBytes = New-Object byte[] ($issuer.Next - $issuer.Start)
    [Array]::Copy($b, $issuer.Start, $issuerBytes, 0, $issuerBytes.Length)
    $this = Read-Tlv $b $issuer.Next
    $nextUpdate = $null
    $n = Read-Tlv $b $this.Next
    if ($n.Tag -eq 0x17 -or $n.Tag -eq 0x18) { $nextUpdate = ConvertFrom-DerTime $b $n }
    $isDelta = $false
    # Delta CRL Indicator 2.5.29.27 = 06 03 55 1D 1B somewhere in the extensions
    for ($i = $this.Next; $i -lt $tbs.Next - 5; $i++) {
        if ($b[$i] -eq 0x06 -and $b[$i + 1] -eq 0x03 -and $b[$i + 2] -eq 0x55 -and $b[$i + 3] -eq 0x1D -and $b[$i + 4] -eq 0x1B) { $isDelta = $true; break }
    }
    [pscustomobject]@{
        Issuer     = (New-Object System.Security.Cryptography.X509Certificates.X500DistinguishedName (, $issuerBytes)).Name
        ThisUpdate = ConvertFrom-DerTime $b $this
        NextUpdate = $nextUpdate
        Type       = if ($isDelta) { 'Delta' } else { 'Base' }
    }
}

# --- collect the sources ---------------------------------------------------------------------------
$sources = New-Object System.Collections.Generic.List[object]
foreach ($u in $Url) { $sources.Add([pscustomobject]@{ Kind = 'Url'; Value = $u }) }
foreach ($c in $CertificatePath) {
    $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 (Resolve-Path $c).Path
    $cdp = $cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.31' }
    if (-not $cdp) { Write-Warning "$c has no CRL distribution point."; continue }
    foreach ($m in [regex]::Matches($cdp.Format($false), 'https?://[^\s,]+')) {
        $sources.Add([pscustomobject]@{ Kind = 'Url'; Value = $m.Value })
    }
}
if (-not $Path -and -not $Url -and -not $CertificatePath) {
    $enroll = Join-Path $env:SystemRoot 'System32\CertSrv\CertEnroll'
    if (Test-Path $enroll) { $Path = Join-Path $enroll '*.crl' }
    else { throw 'Nothing to check. Use -Url, -Path or -CertificatePath.' }
}
foreach ($p in $Path) { foreach ($f in Get-ChildItem $p) { $sources.Add([pscustomobject]@{ Kind = 'File'; Value = $f.FullName }) } }

# --- check ------------------------------------------------------------------------------------------
$now = [datetime]::UtcNow
$results = foreach ($s in ($sources | Sort-Object Value -Unique)) {
    try {
        $bytes = if ($s.Kind -eq 'Url') {
            (Invoke-WebRequest -Uri $s.Value -UseBasicParsing -TimeoutSec 15).Content
        } else { [System.IO.File]::ReadAllBytes($s.Value) }
        if ($bytes -is [string]) { $bytes = [System.Text.Encoding]::GetEncoding(28591).GetBytes($bytes) }
        $crl = Read-Crl $bytes
        if (-not $crl.NextUpdate) { $status = 'OK'; $left = 'no expiry' }
        else {
            $life = ($crl.NextUpdate - $crl.ThisUpdate).TotalHours
            $remaining = ($crl.NextUpdate - $now).TotalHours
            $status = if ($remaining -le 0) { 'Expired' } elseif ($remaining -lt $life * $WarnPercent / 100) { 'Warning' } else { 'OK' }
            $left = if ($remaining -ge 48) { '{0:N0} days' -f ($remaining / 24) } else { '{0:N1} hours' -f $remaining }
        }
        [pscustomobject]@{ Status = $status; Type = $crl.Type; Issuer = $crl.Issuer; ThisUpdate = $crl.ThisUpdate.ToLocalTime(); NextUpdate = if ($crl.NextUpdate) { $crl.NextUpdate.ToLocalTime() }; Left = $left; Source = $s.Value }
    }
    catch {
        [pscustomobject]@{ Status = 'Error'; Type = ''; Issuer = ''; ThisUpdate = $null; NextUpdate = $null; Left = $_.Exception.Message; Source = $s.Value }
    }
}

$results | Format-Table Status, Type, Issuer, NextUpdate, Left, Source -AutoSize -Wrap
$bad = @($results | Where-Object Status -ne 'OK')
if ($bad.Count) {
    Write-Host ("{0} of {1} CRLs need attention." -f $bad.Count, @($results).Count) -ForegroundColor Yellow
    exit 1
}
Write-Host ("All {0} CRLs OK." -f @($results).Count) -ForegroundColor Green
exit 0
