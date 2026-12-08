<#
.SYNOPSIS
Writes the test files of the Configuration Manager site pack for Maester from the site module's own check list.

.DESCRIPTION
WHAT: the pack in maester-pack/configmgr-site shows the results of a site assessment inside a Maester report.
It does NOT read the site itself. It reads the results.json that Invoke-SccmAssessment.ps1 wrote ("import
shape"; the maintainer's decision of 2026-12-08: build this now, a live connector later).

WHY A GENERATOR: Maester needs one test function per row, with a fixed Id, title and severity. Writing 56 files
by hand would drift from the module. This script reads the module (check table, each check's name, area and
help) and writes one .ps1 and one .md per check. Run it again whenever a check is added or renamed; the unit
test "pack is in step with the module" fails until you do.

WHAT IT WRITES, per check:
  tests/Test.MP.<Code>.<AREA><nnn>.ps1   a function with the [MaesterTest] attribute that calls the helper
  tests/Test.MP.<Code>.<AREA><nnn>.md    the page Maester shows: what the check does and where the result came from

MAPPING, decided by the maintainer 2026-12-08 ("utilize Maester's system fully"; to be reviewed after live runs):
  Severity = the check's Priority (High, Medium, Low); an Info row is reported with severity Info. Both are set
  AT RUN TIME by the helper, and the attribute carries no Severity: Maester prefers the attribute's severity to
  the row's, so a fixed value there made Info rows show the check's priority (found by the offline run test,
  2026-12-08). Cost: Maester's test list shows no severity for these tests until they have run.
  UserImpact and ImplementationCost are written only for checks listed in $FixRating below. The list is EMPTY
  until the maintainer accepts the proposals in the check list Sheet.

PROVISIONAL, not yet decided by the maintainer (each is one value below): the pack's Code, its folder and the
shape of the test Id.

.PARAMETER Code
The pack's code, the middle part of every test Id. Provisional: CMSITE.

.PARAMETER PackPath
The pack folder. Tests are written to its tests subfolder; files there that this script wrote earlier are replaced.

.EXAMPLE
.\tools\Build-SctMaesterPack.ps1

.NOTES
Runs on Windows PowerShell 5.1 and PowerShell 7. Touches nothing outside the pack's tests folder.
#>
[CmdletBinding()]
param(
    [string] $Code = 'CMSITE',
    [string] $PackPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'maester-pack/configmgr-site')
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# UserImpact and ImplementationCost per check, in Maester's words (Low, Medium, High). EMPTY ON PURPOSE:
# the proposals are in the check list Sheet for the maintainer to accept. Add accepted rows like this:
#   'SCT.SITE.001' = @{ UserImpact = 'Low'; ImplementationCost = 'Medium' }
$FixRating = @{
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
Get-ChildItem -LiteralPath $testFolder -Filter "Test.MP.$Code.*" -File | Remove-Item -Force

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

    # SCT.SITE.001 -> SITE001. Provisional shape: Maester takes the pack code as the text between "MP." and
    # the LAST dot, so the rest of the Id must not hold a dot.
    $parts = $check.Id -split '\.'
    $short = $parts[1] + $parts[2]
    $testId = "MP.$Code.$short"
    $functionName = 'Test-CmSite' + $parts[1].Substring(0, 1) + $parts[1].Substring(1).ToLower() + $parts[2]
    $title = ($name -replace "'", "''")

    $rating = ''
    if ($FixRating.ContainsKey($check.Id)) {
        $rating = "        UserImpact = '$($FixRating[$check.Id].UserImpact)',`n        ImplementationCost = '$($FixRating[$check.Id].ImplementationCost)',`n"
    }
    $ps = @"
function $functionName {
    <#
    .SYNOPSIS
    Shows site check $($check.Id) from an imported assessment. GENERATED by tools/Build-SctMaesterPack.ps1; do not edit.
    #>
    [MaesterTest(
        Id = '$testId',
        Title = '$title',
        Product = 'Configuration Manager',
        Feature = '$($area -replace "'", "''")',
        Area = 'Site assessment',
        ResourceType = 'Site',
$rating        Service = 'None',
        Tag = ('ConfigMgrSite', '$($check.Id)')
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    # Severity is given at run time (the check's priority, or Info for an information row): Maester lets the
    # attribute's severity win over the row's, so a fixed one here would hide Info.
    return Invoke-CmSiteImportedCheck -Id '$($check.Id)' -Priority '$($check.Priority)'
}
"@
    $verified = 'Not yet compared with the console on a live site.'
    if ($check.Verified) { $verified = "Compared with the console on Configuration Manager $($check.VerifiedOn)." }
    $md = @"
$synopsis

This row shows site check ``$($check.Id)`` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's ``results.json``, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **$($check.Priority)**.
- Data source: $($check.DataSource) by Microsoft.
- $verified
- Where to look in the console: $($check.Console)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

The result text says what was found. What each check reads, decides and why is in the toolkit's check reference: [docs/03-checks.md](https://github.com/l2g2h/SCCM-Toolkit/blob/main/docs/03-checks.md).

<!--- Results --->
%TestResult%
"@
    [System.IO.File]::WriteAllText((Join-Path $testFolder "Test.$testId.ps1"), ($ps -replace "`r?`n", "`n"), $utf8Bom)
    [System.IO.File]::WriteAllText((Join-Path $testFolder "Test.$testId.md"), ($md -replace "`r?`n", "`n"), $utf8)
    $written++
}
Write-Host "Wrote $written tests to $testFolder"
