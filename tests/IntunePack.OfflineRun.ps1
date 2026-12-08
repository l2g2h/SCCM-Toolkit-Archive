<#
.SYNOPSIS
Runs the Intune pack for Maester against made-up Graph answers, twice, and checks the verdicts. No tenant, no sign-in.

.DESCRIPTION
WHY: none of the pack's tests can be proven without a tenant, but their plumbing can: that every test runs
without an error inside Maester, that "nothing to judge" ends as Skipped, that a failed read ends as
Investigate, and that a configured tenant passes. A fault of exactly this kind (skips shown as Investigate)
sat in the pack for three versions because nothing ran it end to end.

HOW: the script defines its own Invoke-MgGraphRequest and Get-MgContext AFTER loading Maester. PowerShell
prefers a function to a cmdlet of the same name, so Maester's Graph calls land here and are answered from
tests/data/intune-pack. Nothing leaves the computer.

RUN 1, a configured tenant (the data folder): checks the verdicts that do not depend on today's date.
RUN 2, an empty tenant (every list empty): checks Skipped, Failed and Investigate where each belongs.
RUN 3, every read refused: checks that no test passes or fails on a tenant it could not read.

.PARAMETER MaesterModule
Path of Maester.psd1 (Maester 3 or later). Default: the Maester module already loaded or installed.

.EXAMPLE
pwsh -File .\tests\IntunePack.OfflineRun.ps1 -MaesterModule C:\src\maester\powershell\Maester.psd1

.NOTES
PowerShell 7 only. Throws on the first mismatch; prints "Intune pack offline run: OK" otherwise.
Tests that run one of Maester's own tests (4001, 4005, 4007 to 4009, 4011, 1001) are not asserted: their
verdict belongs to Maester.
#>
[CmdletBinding()]
param(
    [string] $MaesterModule = 'Maester'
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$pack = Join-Path $root 'maester-pack/configmgr-migration'
$global:SctStubData = Join-Path $PSScriptRoot 'data/intune-pack'
$global:SctStubMode = 'Data'   # Data | Empty | Refuse

Import-Module $MaesterModule -Force -WarningAction SilentlyContinue

function global:Get-MgContext {
    [pscustomobject]@{ TenantId = '00000000-0000-0000-0000-000000000001'; Account = 'admin@contoso.example'; AuthType = 'Delegated'; Environment = 'Global'; ClientId = 'offline-run'; Scopes = @() }
}
function global:Invoke-MgGraphRequest {
    param($Method = 'GET', $Uri, $Headers, $OutputType = 'Hashtable', $Body)
    if ($global:SctStubMode -eq 'Refuse') { throw 'Response status code does not indicate success: Forbidden (Forbidden). Insufficient privileges to complete the operation.' }
    $data = '{"@odata.context":"offline","value":[]}'
    if ($global:SctStubMode -eq 'Data') {
        foreach ($route in (Get-Content -LiteralPath (Join-Path $global:SctStubData 'routes.json') -Raw | ConvertFrom-Json)) {
            if ("$Uri" -match $route.match) { $data = Get-Content -LiteralPath (Join-Path $global:SctStubData $route.file) -Raw; break }
        }
    }
    if ("$OutputType" -eq 'PSObject') { $data | ConvertFrom-Json } else { $data | ConvertFrom-Json -AsHashtable }
}

function Invoke-Run {
    param([string] $Mode)
    $global:SctStubMode = $Mode
    # Maester keeps Graph answers for the session; each run must start clean.
    if (Get-Command Clear-MtGraphCache -ErrorAction SilentlyContinue) { Clear-MtGraphCache }
    $rows = @(Invoke-MtTest -Path $pack)
    if ($rows.Count -lt 87) { throw "Run '$Mode': the pack returned $($rows.Count) rows; 87 or more were expected (31 Intune and Entra tests, 56 imported site tests)." }
    $errors = @($rows | Where-Object { "$($_.Result)" -eq 'Error' })
    if ($errors.Count -gt 0) { throw "Run '$Mode': $($errors.Count) test(s) ended as Error (first: $($errors[0].Id))." }
    $table = @{}
    foreach ($row in $rows) { $table["$($row.Id)"] = "$($row.Result)" }
    $table
}
function Assert-Result {
    param([string] $Mode, [hashtable] $Table, [hashtable] $Expected)
    foreach ($id in $Expected.Keys) {
        if (-not $Table.ContainsKey($id)) { throw "Run '$Mode': $id is not in the results." }
        if ($Table[$id] -ne $Expected[$id]) { throw "Run '$Mode': $id ended as $($Table[$id]); expected $($Expected[$id])." }
    }
}

try {
    $run = Invoke-Run -Mode 'Data'
    Assert-Result -Mode 'Data' -Table $run -Expected @{
        'MP.CMMIG.2005' = 'Passed'        # information row
        'MP.CMMIG.3003' = 'Passed'        # an assigned policy turns cloud Kerberos trust on
        'MP.CMMIG.3004' = 'Passed'        # information row
        'MP.CMMIG.3005' = 'Investigate'   # two of four devices are hybrid joined
        'MP.CMMIG.4003' = 'Passed'        # information row
        'MP.CMMIG.4012' = 'Passed'        # an antivirus policy is assigned
        'MP.CMMIG.4013' = 'Passed'        # information row
        'MP.CMMIG.4014' = 'Passed'        # three Group Policy reports
        'MP.CMMIG.4015' = 'Passed'
        'MP.CMMIG.4016' = 'Passed'
    }

    $run = Invoke-Run -Mode 'Empty'
    Assert-Result -Mode 'Empty' -Table $run -Expected @{
        'MP.CMMIG.2003' = 'Skipped'       # no co-managed devices: nothing to judge
        'MP.CMMIG.2004' = 'Skipped'
        'MP.CMMIG.3002' = 'Skipped'       # no Windows device objects
        'MP.CMMIG.3003' = 'Investigate'   # no policy found; Group Policy may be doing it
        'MP.CMMIG.3005' = 'Skipped'
        'MP.CMMIG.4002' = 'Failed'        # ran, and nothing is configured
        'MP.CMMIG.4004' = 'Failed'
        'MP.CMMIG.4006' = 'Failed'
        'MP.CMMIG.4010' = 'Failed'
        'MP.CMMIG.4012' = 'Failed'
        'MP.CMMIG.4014' = 'Investigate'   # nothing imported: an open question, not a fault
        'MP.CMMIG.4015' = 'Skipped'
        'MP.CMMIG.4016' = 'Skipped'
    }

    $run = Invoke-Run -Mode 'Refuse'
    # A tenant that could not be read must never pass or fail in the pack's own tests.
    $own = @('2001', '2002', '2003', '2004', '2005', '3001', '3002', '3003', '3004', '3005', '4002', '4003', '4004', '4006', '4010', '4012', '4013', '4014', '4015', '4016')
    foreach ($number in $own) {
        $id = "MP.CMMIG.$number"
        if (-not $run.ContainsKey($id)) { throw "Run 'Refuse': $id is not in the results." }
        if ($run[$id] -ne 'Investigate') { throw "Run 'Refuse': $id ended as $($run[$id]); a test that could not read the tenant must end as Investigate." }
    }
    'Intune pack offline run: OK'
}
finally {
    Remove-Item -Path Function:\Invoke-MgGraphRequest, Function:\Get-MgContext -ErrorAction SilentlyContinue
    Remove-Variable -Name SctStubData, SctStubMode -Scope Global -ErrorAction SilentlyContinue
}
