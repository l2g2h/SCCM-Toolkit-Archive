<#
.SYNOPSIS
Writes the "imported site assessment" tests of the Maester pack from the site module's own check list.

.DESCRIPTION
WHAT: the pack maester-pack/configmgr-migration holds two kinds of test. Tests 1xxx to 4xxx read Intune and
Microsoft Entra ID. Tests 9xxx (written by THIS script) show the results of a site assessment inside Maester.
They do NOT read the site: they read the results.json that Invoke-SccmAssessment.ps1 wrote ("import shape";
maintainer's decision 2026-12-08: build this now, a live connector later). One pack, no second code
(maintainer's decision 2026-12-08).

WHY A GENERATOR: Maester needs one test function per row, with a fixed Id and title. Writing 56 files by hand
would drift from the module. This script reads the module (check table, each check's name, area and help) and
writes one .ps1 and one .md per check. Run it again whenever a check is added or renamed; the unit test
tests/SccmSitePack.Tests.ps1 fails until you do.

TEST NUMBERS: each site check has a fixed number from 9001 up, kept in tools/site-check-numbers.json. A new
check gets the next free number and the file is saved; a number is never reused or changed, because Maester
identifies a test by its Id (MP.CMMIG.9001) in reports, comparisons between runs and config files.

WHAT IT WRITES, per check:
  tests/Test.MP.CMMIG.9nnn.ps1   a function with the [MaesterTest] attribute that calls the helper
  tests/Test.MP.CMMIG.9nnn.md    the page Maester shows: what the check does and where the result came from

RATINGS, decided by the maintainer 2026-12-08 ("utilize Maester's system fully"; to be reviewed after live runs):
  Severity = the check's Priority (High, Medium, Low), written into each test's attribute so Maester's list of
  tests shows it before a run (maintainer's decision 2026-12-08, after seeing both ways). Consequence he
  accepted: a row that only informs (toolkit status Info) carries its check's Priority as severity, not Info,
  because Maester lets the attribute's severity win over anything the test reports at run time.
  UserImpact and ImplementationCost come from $FixRating below: how much end users notice the fix, and the
  effort of the fix. The maintainer set each value on 2026-12-08, question by question. Checks that only inform
  have none.

.PARAMETER PackPath
The pack folder. Tests are written to its tests subfolder; only files numbered 9000 and up are replaced.

.EXAMPLE
.\tools\Build-SctMaesterPack.ps1

.NOTES
Runs on Windows PowerShell 5.1 and PowerShell 7. Touches only the 9xxx files in the pack's tests folder and
tools/site-check-numbers.json.
#>
[CmdletBinding()]
param(
    [string] $PackPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'maester-pack/configmgr-migration')
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$Code = 'CMMIG'

# UserImpact (how much end users notice the fix) and ImplementationCost (effort of the fix) per check, in
# Maester's words. SET BY THE MAINTAINER on 2026-12-08, one question per check; change a value only on his word.
# A check that is not listed only informs and gets no rating.
$FixRating = @{
    'SCT.ACCT.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'High' }
    'SCT.ACCT.002' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.BG.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.CLIENT.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.CLIENT.002' = @{ UserImpact = 'Low'; ImplementationCost = 'High' }
    'SCT.CLIENT.003' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.CLIENT.004' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.CLIENT.005' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.CLOUD.004' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.COLL.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.COMGMT.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.COMGMT.005' = @{ UserImpact = 'Medium'; ImplementationCost = 'High' }
    'SCT.DISC.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.OPS.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'High' }
    'SCT.OPS.002' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.OPS.003' = @{ UserImpact = 'Medium'; ImplementationCost = 'High' }
    'SCT.OPS.004' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.OPS.005' = @{ UserImpact = 'Medium'; ImplementationCost = 'Medium' }
    'SCT.SEC.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'Low' }
    'SCT.SEC.002' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.SEC.005' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.SITE.001' = @{ UserImpact = 'High'; ImplementationCost = 'High' }
    'SCT.SITE.002' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.SRV.001' = @{ UserImpact = 'Medium'; ImplementationCost = 'High' }
    'SCT.SRV.002' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
    'SCT.SUP.003' = @{ UserImpact = 'Medium'; ImplementationCost = 'High' }
}

$root = Split-Path $PSScriptRoot -Parent
$modulePath = Join-Path $root 'src/SccmToolkit/SccmToolkit.psd1'
$sourcePath = Join-Path $root 'src/SccmToolkit/SccmToolkit.psm1'
Import-Module $modulePath -Force

# Each check function sets $name and $area as plain strings near its top. Read them from the source, so the
# pack's titles are exactly the names the module prints.
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($sourcePath, [ref]$tokens, [ref]$errors)
$functions = @{}
foreach ($f in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $functions[$f.Name] = $f }

function Get-AssignedString {
    param($FunctionAst, [string] $Variable)
    $found = $FunctionAst.FindAll({
            param($n)
            $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and
            $n.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and
            $n.Left.VariablePath.UserPath -eq $Variable
        }, $true) | Select-Object -First 1
    if ($null -eq $found) { return '' }
    $value = $found.Right
    if ($value -is [System.Management.Automation.Language.CommandExpressionAst]) { $value = $value.Expression }
    if ($value -is [System.Management.Automation.Language.StringConstantExpressionAst]) { return [string]$value.Value }
    ''
}

$testFolder = Join-Path $PackPath 'tests'
if (-not (Test-Path -LiteralPath $testFolder)) { $null = New-Item -ItemType Directory -Path $testFolder -Force }
Get-ChildItem -LiteralPath $testFolder -Filter "Test.MP.$Code.9*" -File | Remove-Item -Force

# The fixed number of each site check. New checks get the next free number; nothing is ever renumbered.
$numberFile = Join-Path $PSScriptRoot 'site-check-numbers.json'
$numbers = [ordered]@{}
if (Test-Path -LiteralPath $numberFile) {
    $saved = Get-Content -LiteralPath $numberFile -Raw | ConvertFrom-Json
    foreach ($property in $saved.PSObject.Properties) { $numbers[$property.Name] = [int]$property.Value }
}
$next = 9001
foreach ($value in $numbers.Values) { if ($value -ge $next) { $next = $value + 1 } }
foreach ($check in Get-SctCheck) {
    if (-not $numbers.Contains($check.Id)) { $numbers[$check.Id] = $next; $next++ }
}
$numberText = ($numbers | ConvertTo-Json) -replace "`r?`n", "`n"
[System.IO.File]::WriteAllText($numberFile, $numberText + "`n", (New-Object System.Text.UTF8Encoding($false)))

$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8 = New-Object System.Text.UTF8Encoding($false)
$written = 0
foreach ($check in Get-SctCheck) {
    if (-not $functions.ContainsKey($check.Command)) { throw "No function $($check.Command) for $($check.Id)." }
    $name = Get-AssignedString -FunctionAst $functions[$check.Command] -Variable 'name'
    $area = Get-AssignedString -FunctionAst $functions[$check.Command] -Variable 'area'
    if (-not $name) { throw "$($check.Id): could not read the check's name from $($check.Command)." }
    if (-not $area) { $area = 'Site' }
    $synopsis = "$((Get-Help $check.Command).Synopsis)".Trim()

    $parts = $check.Id -split '\.'
    $testId = "MP.$Code.$($numbers[$check.Id])"
    $functionName = 'Test-CmMigrationSite' + $parts[1].Substring(0, 1) + $parts[1].Substring(1).ToLower() + $parts[2]
    $title = ($name -replace "'", "''")

    $rating = ''
    if ($FixRating.ContainsKey($check.Id)) {
        $rating = "        UserImpact = '$($FixRating[$check.Id].UserImpact)',`n        ImplementationCost = '$($FixRating[$check.Id].ImplementationCost)',`n"
    }
    $ps = @"
function $functionName {
    <#
    .SYNOPSIS
    Shows site check $($check.Id) ($name) from an imported assessment. GENERATED by tools/Build-SctMaesterPack.ps1; do not edit.
    #>
    [MaesterTest(
        Id = '$testId',
        Title = '$title',
        Product = 'Configuration Manager migration',
        Feature = '$($area -replace "'", "''")',
        Area = 'Site assessment',
        ResourceType = 'Site',
        Severity = '$($check.Priority)',
$rating        Service = 'None',
        Tag = ('ConfigMgrSite', '$($check.Id)')
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return Invoke-CmSiteImportedCheck -Id '$($check.Id)'
}
"@
    $verified = 'Not yet compared with the console on a live site.'
    if ($check.Verified) { $verified = "Compared with the console on Configuration Manager $($check.VerifiedOn)." }
    # "Remediation action": the check's what-to-do text (Get-SctCheck, WhatToDo) with its Microsoft link made
    # clickable; a check that only informs, or has no text yet, points to the check reference instead.
    $remediation = "This check only informs, or has no advice written yet. What each check reads, decides and why is in the toolkit's check reference: [docs/03-checks.md](https://github.com/l2g2h/SCCM-Toolkit/blob/main/docs/03-checks.md)."
    if ("$($check.WhatToDo)") {
        $remediation = [regex]::Replace("$($check.WhatToDo)", 'See (https://\S+)$', 'See [Microsoft''s documentation]($1).')
    }
    $md = @"
$synopsis

This row shows site check ``$($check.Id)`` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's ``results.json``, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **$($check.Priority)**.
- Data source: $($check.DataSource) by Microsoft.
- $verified
- Where to look in the console: $($check.Console)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

$remediation

<!--- Results --->
%TestResult%
"@
    [System.IO.File]::WriteAllText((Join-Path $testFolder "Test.$testId.ps1"), ($ps -replace "`r?`n", "`n"), $utf8Bom)
    [System.IO.File]::WriteAllText((Join-Path $testFolder "Test.$testId.md"), ($md -replace "`r?`n", "`n"), $utf8)
    $written++
}
Write-Host "Wrote $written tests to $testFolder"
