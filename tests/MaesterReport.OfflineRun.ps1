<#
.SYNOPSIS
Runs Invoke-CmMigrationPack.ps1 -MaesterReport against an empty made-up tenant and checks that Maester's own
report is written. No tenant, no sign-in.

.DESCRIPTION
WHY: -MaesterReport is the only path that installs the pack (Install-MtPack from the local folder) and runs it
through Invoke-Maester. Run on a bare folder, Maester does not load the pack's helpers and every test ends as
Error; this run proves the install-then-run route end to end, on Windows in the workflow.

HOW: the script defines its own Invoke-MgGraphRequest and Get-MgContext as global functions (PowerShell
prefers a function to a cmdlet of the same name), every Graph list is answered empty, and the run script is
started in a new temporary folder with -IntuneOnly -SkipConnect -SkipInstall. The folder is deleted at the end.
The pack store copy that Install-MtPack keeps under the user profile (.maester\packs) is left alone.

CHECKS: 31 result rows and none is Error; the run folder holds a "maester" folder with an HTML report;
maester-config.json and maester-packs.lock.json were written to the folder the script ran from.

.PARAMETER MaesterPath
A clone of Maester (its powershell\Maester.psd1 is used), version 3 or later.

.EXAMPLE
pwsh -File .\tests\MaesterReport.OfflineRun.ps1 -MaesterPath C:\src\maester

.NOTES
PowerShell 7 only. Throws on the first mismatch; prints "Maester report offline run: OK" otherwise.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $MaesterPath
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

function global:Get-MgContext {
    [pscustomobject]@{ TenantId = '00000000-0000-0000-0000-000000000001'; Account = 'admin@contoso.example'; AuthType = 'Delegated'; Environment = 'Global'; ClientId = 'offline-run'; Scopes = @() }
}
function global:Invoke-MgGraphRequest {
    param($Method = 'GET', $Uri, $Headers, $OutputType = 'Hashtable', $Body)
    $data = '{"@odata.context":"offline","value":[]}'
    if ("$OutputType" -eq 'PSObject') { $data | ConvertFrom-Json } else { $data | ConvertFrom-Json -AsHashtable }
}

$work = Join-Path ([System.IO.Path]::GetTempPath()) ("sct-maester-report-" + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
Push-Location $work
try {
    & (Join-Path $root 'Invoke-CmMigrationPack.ps1') -MaesterPath $MaesterPath -IntuneOnly -SkipConnect -SkipInstall -Quiet -MaesterReport -WarningAction SilentlyContinue | Out-Null
    $runFolder = @(Get-ChildItem -LiteralPath (Join-Path $work 'Output') -Directory)
    if ($runFolder.Count -ne 1) { throw "Expected one run folder under Output; found $($runFolder.Count)." }
    $rows = @(Get-Content -LiteralPath (Join-Path $runFolder[0].FullName 'results.json') -Raw | ConvertFrom-Json)
    if ($rows.Count -ne 31) { throw "Expected 31 rows with -IntuneOnly; found $($rows.Count)." }
    $errors = @($rows | Where-Object { $_.Result -eq 'Error' })
    if ($errors.Count -gt 0) { throw "$($errors.Count) test(s) ended as Error (first: $($errors[0].Id)). The pack's helpers were probably not loaded." }
    $html = @(Get-ChildItem -LiteralPath (Join-Path $runFolder[0].FullName 'maester') -Filter '*.html')
    if ($html.Count -lt 1) { throw "No HTML report in the run folder's 'maester' folder." }
    foreach ($name in 'maester-config.json', 'maester-packs.lock.json') {
        if (-not (Test-Path -LiteralPath (Join-Path $work $name))) { throw "$name was not written to the folder the script ran from." }
    }
    "Rows: $($rows.Count). Report: $($html[0].Name) ($($html[0].Length) bytes)."
    'Maester report offline run: OK'
}
finally {
    Pop-Location
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
