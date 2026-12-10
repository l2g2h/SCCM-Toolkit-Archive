<#
.SYNOPSIS
Runs the pack's imported site assessment tests (MP.CMMIG.9xxx) in Maester against a made-up results file and
checks every mapping. No site, no sign-in.

.DESCRIPTION
WHY: the unit tests check that the generated test files match the module. They cannot check what Maester makes
of them, because that needs Maester itself. This script does: it writes a Contoso results.json with one row of
each status, runs the pack with Invoke-MtTest, and compares each result with the mapping in the pack's README.
The test workflow runs it on every push; run it by hand after changing the pack's helpers.

.PARAMETER MaesterModule
Path of Maester.psd1 (Maester 3 or later). Default: the Maester module already loaded or installed.

.EXAMPLE
pwsh -File .\tests\SitePack.OfflineRun.ps1 -MaesterModule C:\src\maester\powershell\Maester.psd1

.NOTES
PowerShell 7 only (Maester 3 needs it). Throws on the first mismatch; prints "Site pack offline run: OK" otherwise.
#>
[CmdletBinding()]
param(
    [string] $MaesterModule = 'Maester'
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module $MaesterModule -Force -WarningAction SilentlyContinue
Import-Module (Join-Path $root 'src/SccmToolkit/SccmToolkit.psd1') -Force

$work = Join-Path ([System.IO.Path]::GetTempPath()) ("sitepack-" + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $work
try {
    # One row per status the toolkit can write. SCT.ACCT.001 is left out on purpose: "not in the file".
    $rows = @(
        [pscustomobject]@{ Id = 'SCT.SITE.001'; Name = 'Site version is in support'; Area = 'Site'; Priority = 'Medium'; Status = 'Pass'; Summary = 'Version 2603 is in support.'; SiteCode = 'CON'; Source = 'https://learn.microsoft.com/intune/configmgr/'; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = '2026-12-08T09:00:00' }
        [pscustomobject]@{ Id = 'SCT.SITE.002'; Name = 'Site backup task is enabled'; Area = 'Site'; Priority = 'High'; Status = 'Fail'; Summary = 'The backup task is disabled.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = '2026-12-08T09:00:00' }
        [pscustomobject]@{ Id = 'SCT.SUP.003'; Name = 'Software update points use SSL to WSUS'; Area = 'Software updates'; Priority = 'Medium'; Status = 'Warning'; Summary = 'One software update point does not use SSL.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = '2026-12-08T09:00:00' }
        [pscustomobject]@{ Id = 'SCT.REPL.001'; Name = 'Applications to replace'; Area = 'Replacement'; Priority = 'High'; Status = 'Info'; Summary = '120 applications.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = '2026-12-08T09:00:00' }
        [pscustomobject]@{ Id = 'SCT.SRV.001'; Name = 'Site server disks have free space'; Area = 'Server'; Priority = 'Medium'; Status = 'Investigate'; Summary = 'Could not run: access was refused.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = '2026-12-08T09:00:00' }
        [pscustomobject]@{ Id = 'SCT.BG.001'; Name = 'Boundary groups have boundaries and site systems'; Area = 'Boundaries'; Priority = 'Low'; Status = 'Skipped'; Summary = 'There are no boundary groups.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = '2026-12-08T09:00:00' }
    )
    $rows | Export-SctResult -Path (Join-Path $work 'results.json') | Out-Null

    Push-Location $work
    try { $results = @(Invoke-MtTest -Path (Join-Path $root 'maester-pack/configmgr-migration')) }
    finally { Pop-Location }

    # Test Ids come from the fixed numbers in tools/site-check-numbers.json.
    $numbers = Get-Content -LiteralPath (Join-Path $root 'tools/site-check-numbers.json') -Raw | ConvertFrom-Json
    $idOf = { param($check) "MP.CMMIG.$($numbers.PSObject.Properties[$check].Value)" }
    $expected = [ordered]@{
        (& $idOf 'SCT.SITE.001') = @{ Result = 'Passed'; Starts = 'Pass:' }
        (& $idOf 'SCT.SITE.002') = @{ Result = 'Failed'; Starts = 'Fail:'; Severity = 'High' }
        (& $idOf 'SCT.SUP.003')  = @{ Result = 'Failed'; Starts = 'Warning:' }
        (& $idOf 'SCT.REPL.001') = @{ Result = 'Passed'; Starts = 'Info:'; Severity = 'High' }   # an Info row keeps its check's priority
        (& $idOf 'SCT.SRV.001')  = @{ Result = 'Investigate'; Starts = 'Investigate:' }
        (& $idOf 'SCT.BG.001')   = @{ Result = 'Skipped' }
        (& $idOf 'SCT.ACCT.001') = @{ Result = 'Skipped' }
    }
    $results = @($results | Where-Object { "$($_.Id)" -match '^MP\.CMMIG\.9\d+$' })
    if ($results.Count -lt 56) { throw "The pack returned $($results.Count) rows; 56 or more were expected." }
    foreach ($id in $expected.Keys) {
        $row = $results | Where-Object { $_.Id -eq $id } | Select-Object -First 1
        if (-not $row) { throw "$id is not in the results." }
        $want = $expected[$id]
        if ("$($row.Result)" -ne $want.Result) { throw "$id ended as $($row.Result); expected $($want.Result)." }
        if ($want.ContainsKey('Starts')) {
            $text = "$($row.ResultDetail.TestResult)".TrimStart()
            if (-not $text.StartsWith($want.Starts)) { throw "$id result text does not start with '$($want.Starts)': $($text.Substring(0, [math]::Min(60, $text.Length)))" }
        }
        if ($want.ContainsKey('Severity') -and "$($row.Severity)" -ne $want.Severity) { throw "$id has severity $($row.Severity); expected $($want.Severity)." }
    }
    # No results file at all: every row must say it could not run, as Investigate.
    Remove-Item -LiteralPath (Join-Path $work 'results.json') -Force
    Push-Location $work
    try { $empty = @(Invoke-MtTest -Path (Join-Path $root 'maester-pack/configmgr-migration')) }
    finally { Pop-Location }
    $empty = @($empty | Where-Object { "$($_.Id)" -match '^MP\.CMMIG\.9\d+$' })
    $notInvestigate = @($empty | Where-Object { "$($_.Result)" -ne 'Investigate' })
    if ($notInvestigate.Count -gt 0) { throw "With no results file, $($notInvestigate.Count) rows did not end as Investigate (first: $($notInvestigate[0].Id) = $($notInvestigate[0].Result))." }
    'Site pack offline run: OK'
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
