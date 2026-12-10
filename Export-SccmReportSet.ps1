<#
.SYNOPSIS
Builds one folder of reports from a finished assessment run: a summary page that links to everything else.

.DESCRIPTION
WHAT IT DOES, in numbered steps shown on screen:
  1. Reads the site results of a run (results.json written by Invoke-SccmAssessment.ps1).
  2. Writes the findings page (findings.html) and the site documentation (site-documentation.html and .json).
  3. When -PackResultPath is given, writes the combined page of site checks and Intune tests (combined.html).
  4. When -DeviceResultPath is given, writes the device report (devices.html and devices.csv).
  5. Writes the Word document (Assessment.docx) unless -NoWord is given.
  6. Writes index.html: the counts, the findings that need attention, and a link to each of the files above.

THREE SCENARIOS (the maintainer's decision, 2026-12-08: different engagements need different reports):
  Site          a Configuration Manager assessment alone. Needs -ResultPath.
  CoManagement  the site AND Intune, for an organisation that is co-managed or moving. Needs -ResultPath and
                -PackResultPath. Adds the side-by-side page (combined.html), the Intune page (intune.html) and
                a section on the Intune tests that need attention to the Word document.
  Intune        Intune and Microsoft Entra alone, for an organisation that has left Configuration Manager.
                Needs -PackResultPath. Writes the Intune page with its "Left behind" section, a Word document
                (Intune.docx) and, when given, the device report. No site pages.
Without -Scenario the script picks one from the files you give: both = CoManagement, only -ResultPath = Site,
only -PackResultPath = Intune. This is a first version; docs/17-report-scenarios.md says what is to be reviewed.

WHAT IT CHANGES: nothing on a site, tenant or device. It reads result files and writes the report folder.

All files hold server names, the site code, account and computer names from the runs. Keep the folder out of
public places.

.PARAMETER Scenario
Site, CoManagement or Intune (see above). Optional: picked from the files given when left out.

.PARAMETER ResultPath
The results.json of a site assessment run. Needed for Site and CoManagement.

.PARAMETER Path
Folder to write the report set to. Default: a folder "report" next to the results file.

.PARAMETER PackResultPath
The results.json written by Invoke-CmMigrationPack.ps1 (the Intune side). Optional.

.PARAMETER DeviceResultPath
Folder or share holding the device module's results files. Optional.

.PARAMETER Title
Title of the summary page and the Word document.

.PARAMETER PreparedFor
Organization the reports are for.

.PARAMETER PreparedBy
Who prepared them.

.PARAMETER NoWord
Do not write the Word document.

.EXAMPLE
.\Export-SccmReportSet.ps1 -ResultPath .\Output\20261207-124200\results.json -PreparedFor 'Contoso'

.EXAMPLE
.\Export-SccmReportSet.ps1 -ResultPath .\Output\20261207-124200\results.json -PackResultPath .\PackOutput\20261207-130000\results.json -DeviceResultPath \\server\share\SccmToolkit

.NOTES
DRAFT: first version, for the maintainer to try. Built from made-up data; not yet run on the files of a real run.
#>
[CmdletBinding()]
param(
    [string] $ResultPath,
    [string] $Path,
    [ValidateSet('Site', 'CoManagement', 'Intune')][string] $Scenario,
    [string] $PackResultPath,
    [string] $DeviceResultPath,
    [string] $Title = 'Configuration Manager assessment',
    [string] $PreparedFor = '',
    [string] $PreparedBy = '',
    [switch] $NoWord
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Write-Step { param([string] $Text) Write-Host $Text }

# ---- Which scenario? -------------------------------------------------------------------------------------
if (-not $Scenario) {
    if ($ResultPath -and $PackResultPath) { $Scenario = 'CoManagement' }
    elseif ($ResultPath) { $Scenario = 'Site' }
    elseif ($PackResultPath) { $Scenario = 'Intune' }
    else { throw 'Give -ResultPath (a site run), -PackResultPath (an Intune pack run), or both.' }
}
if ($Scenario -in @('Site', 'CoManagement') -and -not $ResultPath) { throw "Scenario $Scenario needs -ResultPath: the results.json of a site assessment run." }
if ($Scenario -in @('CoManagement', 'Intune') -and -not $PackResultPath) { throw "Scenario $Scenario needs -PackResultPath: the results.json of an Intune pack run." }
if ($ResultPath -and $Scenario -ne 'Intune') {
    if (-not (Test-Path -LiteralPath $ResultPath)) { throw "Results file not found: $ResultPath" }
    $ResultPath = (Resolve-Path -LiteralPath $ResultPath).Path
}
if ($PackResultPath -and $Scenario -ne 'Site') {
    if (-not (Test-Path -LiteralPath $PackResultPath)) { throw "Pack results file not found: $PackResultPath" }
    $PackResultPath = (Resolve-Path -LiteralPath $PackResultPath).Path
}
if ($Scenario -eq 'Site') { $PackResultPath = '' }
$anchor = $ResultPath
if ($Scenario -eq 'Intune') { $anchor = $PackResultPath }
if (-not $Path) { $Path = Join-Path (Split-Path -Path $anchor -Parent) 'report' }
if (-not (Test-Path -LiteralPath $Path)) { New-Item -ItemType Directory -Path $Path -Force | Out-Null }
$Path = (Resolve-Path -LiteralPath $Path).Path

Import-Module (Join-Path $PSScriptRoot 'src\SccmToolkit\SccmToolkit.psd1') -Force
$encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
$files = New-Object System.Collections.Generic.List[object]
Write-Step "Scenario: $Scenario"

# ---- Scenario Intune: no site. Its own short path through the script. --------------------------------------
if ($Scenario -eq 'Intune') {
    if ($Title -eq 'Configuration Manager assessment') { $Title = 'Intune and Microsoft Entra readiness' }
    Write-Step '[1/4] Intune page'
    $intunePage = @{ PackResultPath = $PackResultPath; Path = (Join-Path $Path 'intune.html'); Title = $Title; IncludeLeftBehind = $true }
    if ($DeviceResultPath) {
        if (-not (Test-Path -LiteralPath $DeviceResultPath)) { throw "Device results folder not found: $DeviceResultPath" }
        $intunePage['DeviceResultPath'] = $DeviceResultPath
    }
    Export-SctIntuneReport @intunePage | Out-Null
    $files.Add([pscustomobject]@{ File = 'intune.html'; Text = 'Intune and Microsoft Entra'; About = 'What is left behind, the tests that need attention with what to do, then every test of the Maester pack.' })
    Write-Step '[2/4] Device report'
    if ($DeviceResultPath) {
        if (-not (Test-Path -LiteralPath $DeviceResultPath)) { throw "Device results folder not found: $DeviceResultPath" }
        Import-Module (Join-Path $PSScriptRoot 'src\SccmToolkit.Device\SccmToolkit.Device.psd1') -Force
        $deviceReport = Export-SctDeviceReport -Path $DeviceResultPath -OutputPath $Path
        $files.Add([pscustomobject]@{ File = 'devices.html'; Text = 'Devices'; About = "$($deviceReport.Devices) device(s): a line per device, a count per check. The same as data: devices.csv." })
    }
    else { Write-Step '      skipped: no -DeviceResultPath given' }
    $pack = @([System.IO.File]::ReadAllText($PackResultPath) | ConvertFrom-Json)
    $pack = @($pack | ForEach-Object { $_ } | Where-Object { "$($_.Id)" -notmatch '^MP\.CMMIG\.9\d+$' })
    Write-Step '[3/4] Word document'
    if (-not $NoWord) {
        Import-Module (Join-Path $PSScriptRoot 'src\SccmToolkit.Word\SccmToolkit.Word.psd1') -Force
        $leftArgs = @{ PackResult = $pack }
        if ($DeviceResultPath) { $leftArgs['DeviceResultPath'] = $DeviceResultPath }
        Export-SctIntuneWordReport -PackResultPath $PackResultPath -Path (Join-Path $Path 'Intune.docx') -LeftBehind @(Get-SctLeftBehind @leftArgs) -Title $Title -PreparedFor $PreparedFor -PreparedBy $PreparedBy | Out-Null
        $files.Add([pscustomobject]@{ File = 'Intune.docx'; Text = 'Word document'; About = 'The same as one document to hand over: what is left behind, what needs attention and what to do, every test.' })
    }
    else { Write-Step '      skipped: -NoWord' }
    Write-Step '[4/4] Summary page'
    $b = New-Object System.Text.StringBuilder
    [void]$b.AppendLine("<!DOCTYPE html><html lang=`"en`"><head><meta charset=`"utf-8`"><title>$(& $encode $Title)</title>")
    [void]$b.AppendLine('<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b;max-width:70rem}h1{font-size:1.6rem}h2{font-size:1.2rem;margin-top:2rem}.tiles span{display:inline-block;margin:0 1rem .6rem 0;padding:.4rem .8rem;border:1px solid #d0d0d0;border-radius:4px}.Failed,.Error{color:#a4262c;font-weight:600}.Investigate{color:#5c2e91;font-weight:600}.Skipped,.NotRun{color:#005a9e;font-weight:600}.Passed{color:#0b6a0b}.note{color:#555;font-size:.85rem}ul.files li{margin:.4rem 0}</style></head><body>')
    [void]$b.AppendLine("<h1>$(& $encode $Title)</h1>")
    $line = "Written $((Get-Date).ToString('yyyy-MM-dd HH:mm'))."
    if ($PreparedFor) { $line = "Prepared for $(& $encode $PreparedFor). $line" }
    if ($PreparedBy) { $line = "$line Prepared by $(& $encode $PreparedBy)." }
    [void]$b.AppendLine("<p class=`"note`">$line Scenario: Intune and Microsoft Entra alone, no Configuration Manager site. Read-only: nothing was changed.</p>")
    [void]$b.Append('<p class="tiles">')
    foreach ($status in @('Failed', 'Investigate', 'Error', 'Skipped', 'NotRun', 'Passed')) {
        $n = @($pack | Where-Object { [string]$_.Result -eq $status }).Count
        if ($n -gt 0) { [void]$b.Append("<span class=`"$status`">${status}: $n</span>") }
    }
    [void]$b.AppendLine('</p>')
    [void]$b.AppendLine('<h2>The reports in this folder</h2><ul class="files">')
    foreach ($f in $files) { [void]$b.AppendLine("<li><a href=`"$($f.File)`">$(& $encode $f.Text)</a>: $(& $encode $f.About)</li>") }
    [void]$b.AppendLine('</ul>')
    [void]$b.AppendLine('<p class="note">None of the Intune tests has yet been proven against a production tenant.</p>')
    [void]$b.AppendLine('</body></html>')
    $index = Join-Path $Path 'index.html'
    [System.IO.File]::WriteAllText($index, $b.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    Write-Step "Report set: $Path"
    Write-Step "Open:       $index"
    return [pscustomobject]@{ Folder = $Path; Index = $index; Scenario = $Scenario; Files = @($files | ForEach-Object { $_.File }) }
}

Write-Step '[1/6] Reading the site results'
$rows = @(Import-SctResult -Path $ResultPath)
Write-Step "      $($rows.Count) checks"

Write-Step '[2/6] Findings page and site documentation'
$rows | Export-SctHtmlReport -Path (Join-Path $Path 'findings.html') -Title $Title | Out-Null
$files.Add([pscustomobject]@{ File = 'findings.html'; Text = 'Findings'; About = 'Every site check, the ones that need attention first.' })
Export-SctSiteDocumentation -Result $rows -Path $Path | Out-Null
$files.Add([pscustomobject]@{ File = 'site-documentation.html'; Text = 'Site documentation'; About = 'What is on the site, by area, without judgement. The same content as data: site-documentation.json.' })

Write-Step '[3/6] Combined page with the Intune results'
if ($PackResultPath) {
    if (-not (Test-Path -LiteralPath $PackResultPath)) { throw "Pack results file not found: $PackResultPath" }
    Export-SctCombinedReport -SiteResultPath $ResultPath -PackResultPath $PackResultPath -Path (Join-Path $Path 'combined.html') | Out-Null
    $files.Add([pscustomobject]@{ File = 'combined.html'; Text = 'Site and Intune side by side'; About = 'The topics where a site check and an Intune test answer the same question, then both lists.' })
}
else { Write-Step '      skipped: scenario Site (no Intune results)' }
if ($PackResultPath) {
    Export-SctIntuneReport -PackResultPath $PackResultPath -Path (Join-Path $Path 'intune.html') | Out-Null
    $files.Add([pscustomobject]@{ File = 'intune.html'; Text = 'Intune and Microsoft Entra'; About = 'Every test of the Maester pack on its own page, the ones that need attention first.' })
}

Write-Step '[4/6] Device report'
$deviceCount = $null
if ($DeviceResultPath) {
    if (-not (Test-Path -LiteralPath $DeviceResultPath)) { throw "Device results folder not found: $DeviceResultPath" }
    Import-Module (Join-Path $PSScriptRoot 'src\SccmToolkit.Device\SccmToolkit.Device.psd1') -Force
    $deviceReport = Export-SctDeviceReport -Path $DeviceResultPath -OutputPath $Path
    $deviceCount = $deviceReport.Devices
    $files.Add([pscustomobject]@{ File = 'devices.html'; Text = 'Devices'; About = "$deviceCount device(s): a line per device, a count per check, the rows that need a look. For Excel: devices.csv." })
}
else { Write-Step '      skipped: no -DeviceResultPath given' }

Write-Step '[5/6] Word document'
if (-not $NoWord) {
    Import-Module (Join-Path $PSScriptRoot 'src\SccmToolkit.Word\SccmToolkit.Word.psd1') -Force
    $word = @{ Result = $rows; Path = (Join-Path $Path 'Assessment.docx'); Title = $Title; PreparedFor = $PreparedFor; PreparedBy = $PreparedBy }
    if ($DeviceResultPath) { $word['DeviceResultPath'] = $DeviceResultPath }
    # "What to do" per finding, from the site module's table.
    $advice = @{}
    foreach ($check in Get-SctCheck) { if ("$($check.WhatToDo)") { $advice[[string]$check.Id] = [string]$check.WhatToDo } }
    $word['WhatToDo'] = $advice
    # Co-management: the Intune tests that need attention go into the same document.
    if ($Scenario -eq 'CoManagement' -and $PackResultPath) { $word['PackResultPath'] = $PackResultPath }
    Export-SctWordReport @word | Out-Null
    $files.Add([pscustomobject]@{ File = 'Assessment.docx'; Text = 'Word document'; About = 'The assessment as one document to hand over.' })
}
else { Write-Step '      skipped: -NoWord' }

Write-Step '[6/6] Summary page'
$order = 'Fail', 'Warning', 'Investigate', 'Pass', 'Info', 'Skipped'
$statusRank = @{ Fail = 0; Warning = 1; Investigate = 2 }
$priorityRank = @{ High = 0; Medium = 1; Low = 2 }
$siteCodes = @($rows | ForEach-Object { $p = $_.PSObject.Properties['SiteCode']; if ($null -ne $p) { [string]$p.Value } } | Where-Object { $_ } | Sort-Object -Unique)
$attention = @($rows | Where-Object { $statusRank.ContainsKey([string]$_.Status) } | Sort-Object { $statusRank[[string]$_.Status] }, { $pr = [string]$_.Priority; if ($priorityRank.ContainsKey($pr)) { $priorityRank[$pr] } else { 9 } }, Id)
$b = New-Object System.Text.StringBuilder
[void]$b.AppendLine("<!DOCTYPE html><html lang=`"en`"><head><meta charset=`"utf-8`"><title>$(& $encode $Title)</title>")
[void]$b.AppendLine('<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b;max-width:70rem}h1{font-size:1.6rem}h2{font-size:1.2rem;margin-top:2rem}table{border-collapse:collapse;width:100%}th,td{border:1px solid #d0d0d0;padding:.4rem .6rem;text-align:left;vertical-align:top;font-size:.9rem}th{background:#f3f3f3}.tiles span{display:inline-block;margin:0 1rem .6rem 0;padding:.4rem .8rem;border:1px solid #d0d0d0;border-radius:4px}.Fail{color:#a4262c;font-weight:600}.Warning{color:#8a5300;font-weight:600}.Investigate{color:#5c2e91;font-weight:600}.Pass{color:#0b6a0b}.note{color:#555;font-size:.85rem}ul.files li{margin:.4rem 0}</style></head><body>')
[void]$b.AppendLine("<h1>$(& $encode $Title)</h1>")
$line = "Written $((Get-Date).ToString('yyyy-MM-dd HH:mm'))."
if ($siteCodes.Count -gt 0) { $line = "Site $(& $encode ($siteCodes -join ', ')). $line" }
if ($PreparedFor) { $line = "Prepared for $(& $encode $PreparedFor). $line" }
if ($PreparedBy) { $line = "$line Prepared by $(& $encode $PreparedBy)." }
[void]$b.AppendLine("<p class=`"note`">$line Scenario: $Scenario. Read-only assessment: nothing was changed.</p>")
[void]$b.Append('<p class="tiles">')
foreach ($s in $order) {
    $n = @($rows | Where-Object { [string]$_.Status -eq $s }).Count
    if ($n -gt 0) { [void]$b.Append("<span class=`"$s`">${s}: $n</span>") }
}
[void]$b.AppendLine('</p>')
[void]$b.AppendLine('<h2>The reports in this folder</h2><ul class="files">')
foreach ($f in $files) { [void]$b.AppendLine("<li><a href=`"$($f.File)`">$(& $encode $f.Text)</a>: $(& $encode $f.About)</li>") }
[void]$b.AppendLine('</ul>')
[void]$b.AppendLine('<h2>What needs attention</h2>')
if ($attention.Count -eq 0) { [void]$b.AppendLine('<p>No check ended in Fail or Warning, and every check could be judged.</p>') }
else {
    [void]$b.AppendLine('<table><tr><th>Check</th><th>Result</th><th>Priority</th><th>What was found</th></tr>')
    foreach ($row in $attention) {
        [void]$b.AppendLine("<tr><td>$(& $encode $row.Name)<br><span class=`"note`">$(& $encode $row.Id)</span></td><td class=`"$($row.Status)`">$($row.Status)</td><td>$(& $encode $row.Priority)</td><td>$(& $encode $row.Summary)</td></tr>")
    }
    [void]$b.AppendLine('</table>')
}
$unverified = @($rows | Where-Object { $p = $_.PSObject.Properties['Verified']; -not ($null -ne $p -and [bool]$p.Value) }).Count
[void]$b.AppendLine("<p class=`"note`">$unverified of $($rows.Count) checks have not yet been confirmed against the Configuration Manager console by the toolkit's maintainers. Treat their findings as leads to confirm.</p>")
[void]$b.AppendLine('</body></html>')
$index = Join-Path $Path 'index.html'
[System.IO.File]::WriteAllText($index, $b.ToString(), (New-Object System.Text.UTF8Encoding($false)))

Write-Step "Report set: $Path"
Write-Step "Open:       $index"
[pscustomobject]@{ Folder = $Path; Index = $index; Scenario = $Scenario; Files = @($files | ForEach-Object { $_.File }) }
