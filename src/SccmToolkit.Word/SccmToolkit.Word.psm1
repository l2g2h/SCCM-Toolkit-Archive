# SccmToolkit.Word: writes the assessment as a Word document (.docx). No installation of Word is needed.
# MIT License. Works on Windows PowerShell 5.1 and PowerShell 7. ASCII only.
#
# The low-level writer (paragraphs, tables, the .docx package) is a vendored copy of the writer in
# https://github.com/l2g2h/maester-secure-score ; see the header of SctWordWriter.ps1 for the commit and the
# rule that keeps the two copies in step. This file only decides WHAT goes into the document.

Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'SctWordWriter.ps1')

$script:SctWordStatusColor = @{ Fail = 'C62828'; Warning = 'B26A00'; Investigate = '5C2E91'; Pass = '2E7D32'; Info = '404040'; Skipped = '005A9E' }
$script:SctWordStatusText = @{ Fail = 'Fail'; Warning = 'Warning'; Investigate = 'Could not be judged'; Pass = 'Pass'; Info = 'For information'; Skipped = 'Nothing to judge' }

function Get-SctWordValue {
    <#
    .SYNOPSIS
    Reads a property that may be missing from a row read back from JSON. Internal.
    #>
    [CmdletBinding()]
    param($Row, [Parameter(Mandatory = $true)][string] $Name)
    if ($null -eq $Row) { return $null }
    $p = $Row.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    $p.Value
}

function Get-SctWordStatusCell {
    <#
    .SYNOPSIS
    A table cell with the status word in its colour, bold. Internal.
    #>
    [CmdletBinding()]
    param([string] $Status)
    $text = $Status
    if ($script:SctWordStatusText.ContainsKey($Status)) { $text = $script:SctWordStatusText[$Status] }
    $color = ''
    if ($script:SctWordStatusColor.ContainsKey($Status)) { $color = $script:SctWordStatusColor[$Status] }
    Get-MtWordParagraph -Runs (Get-MtWordRun -Text $text -Bold -Color $color -Size 19)
}

function Export-SctWordReport {
    <#
    .SYNOPSIS
    Writes the assessment of a site, and optionally the device results, as one Word document.
    .DESCRIPTION
    DRAFT: first version, for the maintainer to try; the layout follows the Copilot readiness document of the
    Maester fork (cover, counts, what needs attention, one table per area) so the two read alike.

    Parts, in order: a cover; "At a glance" (how many checks ended in each result); "What needs attention" (every
    Fail, Warning and could-not-be-judged row, most urgent first); one section per area with every check; when
    -DeviceResultPath is given, "Devices" (one line per device, then the rows that need a look); and a closing note
    on how many checks have not yet been confirmed against the console.

    It reads the rows of a run. It reads nothing from the site.
    .PARAMETER Result
    Rows from Invoke-SctAssessment or Import-SctResult.
    .PARAMETER ResultPath
    A results.json written by the assessment, instead of -Result.
    .PARAMETER Path
    The .docx file to write. An existing file is replaced.
    .PARAMETER DeviceResultPath
    Folder or share holding the device module's results files (<computer name>.json).
    .PARAMETER Title
    Title on the cover.
    .PARAMETER PreparedFor
    Organization the document is for, shown on the cover.
    .PARAMETER PreparedBy
    Who prepared it, shown on the cover and in the footer.
    .PARAMETER AccentColor
    Colour of the title, headings and table headers as six hexadecimal digits.
    .EXAMPLE
    Export-SctWordReport -ResultPath .\Output\20261207-124200\results.json -Path .\Output\20261207-124200\Assessment.docx -PreparedFor 'Contoso'
    .OUTPUTS
    The full path of the document.
    .NOTES
    The document holds server, account and computer names from the run: keep it out of public places.
    Not yet opened in Microsoft Word on real results.
    #>
    [CmdletBinding(DefaultParameterSetName = 'Rows')]
    param(
        [Parameter(Mandatory = $true, ParameterSetName = 'Rows')][AllowEmptyCollection()][object[]] $Result,
        [Parameter(Mandatory = $true, ParameterSetName = 'File')][string] $ResultPath,
        [Parameter(Mandatory = $true)][string] $Path,
        [string] $DeviceResultPath,
        [string] $Title = 'Configuration Manager assessment',
        [string] $PreparedFor = '',
        [string] $PreparedBy = '',
        [string] $AccentColor = '1F3864'
    )
    if ($PSCmdlet.ParameterSetName -eq 'File') {
        if (-not (Test-Path -LiteralPath $ResultPath)) { throw "Results file not found: $ResultPath" }
        # A results.json from the run script is one document with the rows under Results; a bare list of rows
        # is accepted too. (Until 0.1.1 the document itself was taken for a row, which gave an empty report.)
        $document = Get-Content -LiteralPath $ResultPath -Raw | ConvertFrom-Json
        if ($null -ne $document -and $document -isnot [array] -and $null -ne $document.PSObject.Properties['Results']) {
            $Result = @($document.Results)
        }
        else {
            $Result = @($document)
        }
    }
    $rows = @($Result)
    $order = 'Fail', 'Warning', 'Investigate', 'Pass', 'Info', 'Skipped'
    $priorityRank = @{ High = 0; Medium = 1; Low = 2 }
    $statusRank = @{ Fail = 0; Warning = 1; Investigate = 2; Skipped = 3; Info = 4; Pass = 5 }
    $rankOf = {
        param($row)
        $s = 9; $p = 9
        if ($statusRank.ContainsKey([string]$row.Status)) { $s = $statusRank[[string]$row.Status] }
        $pr = [string](Get-SctWordValue -Row $row -Name 'Priority')
        if ($priorityRank.ContainsKey($pr)) { $p = $priorityRank[$pr] }
        ($s * 10) + $p
    }
    $siteCodes = @($rows | ForEach-Object { [string](Get-SctWordValue -Row $_ -Name 'SiteCode') } | Where-Object { $_ } | Sort-Object -Unique)
    $body = New-Object System.Text.StringBuilder

    # Cover
    [void]$body.Append((Get-MtWordParagraph -Text $Title -Style Title))
    $sub = (Get-Date).ToString('yyyy-MM-dd')
    if ($siteCodes.Count -gt 0) { $sub = "Site $($siteCodes -join ', ')   |   $sub" }
    [void]$body.Append((Get-MtWordParagraph -Text $sub -Style Subtitle))
    if ($PreparedFor) { [void]$body.Append((Get-MtWordParagraph -Text "Prepared for $PreparedFor")) }
    if ($PreparedBy) { [void]$body.Append((Get-MtWordParagraph -Text "Prepared by $PreparedBy")) }
    [void]$body.Append((Get-MtWordParagraph -Text 'This document reports what a read-only assessment found. Nothing was changed on the site.' -Style Note))

    # At a glance
    [void]$body.Append((Get-MtWordParagraph -Text 'At a glance' -Style Heading1))
    $countRows = New-Object System.Collections.Generic.List[object]
    foreach ($s in $order) {
        $n = @($rows | Where-Object { [string]$_.Status -eq $s }).Count
        if ($n -gt 0) { $countRows.Add(@((Get-SctWordStatusCell -Status $s), "$n")) }
    }
    [void]$body.Append((Get-MtWordParagraph -Text "$($rows.Count) checks were run."))
    [void]$body.Append((Get-MtWordTable -Header 'Result', 'Checks' -Row $countRows.ToArray() -Width 4000, 2000 -HeaderFill $AccentColor))

    # What needs attention
    [void]$body.Append((Get-MtWordParagraph -Text 'What needs attention' -Style Heading1))
    $attention = @($rows | Where-Object { [string]$_.Status -eq 'Fail' -or [string]$_.Status -eq 'Warning' -or [string]$_.Status -eq 'Investigate' } | Sort-Object { & $rankOf $_ }, Id)
    if ($attention.Count -eq 0) { [void]$body.Append((Get-MtWordParagraph -Text 'No check ended in Fail or Warning, and every check could be judged.')) }
    else {
        $list = New-Object System.Collections.Generic.List[object]
        foreach ($row in $attention) {
            $list.Add(@("$($row.Name) ($($row.Id))", (Get-SctWordStatusCell -Status ([string]$row.Status)), [string](Get-SctWordValue -Row $row -Name 'Priority'), [string]$row.Summary))
        }
        [void]$body.Append((Get-MtWordTable -Header 'Check', 'Result', 'Priority', 'What was found' -Row $list.ToArray() -Width 3600, 1500, 1100, 6760 -HeaderFill $AccentColor))
    }

    # One section per area
    [void]$body.Append((Get-MtWordParagraph -Text 'All checks by area' -Style Heading1))
    foreach ($area in @($rows | ForEach-Object { [string]$_.Area } | Sort-Object -Unique)) {
        [void]$body.Append((Get-MtWordParagraph -Text $area -Style Heading2 -KeepNext))
        $list = New-Object System.Collections.Generic.List[object]
        foreach ($row in @($rows | Where-Object { [string]$_.Area -eq $area } | Sort-Object { & $rankOf $_ }, Id)) {
            $list.Add(@("$($row.Name) ($($row.Id))", (Get-SctWordStatusCell -Status ([string]$row.Status)), [string]$row.Summary))
        }
        [void]$body.Append((Get-MtWordTable -Header 'What was checked', 'Result', 'What was found' -Row $list.ToArray() -Width 3900, 1700, 7360 -HeaderFill $AccentColor))
    }

    # Devices
    if ($DeviceResultPath) {
        if (-not (Test-Path -LiteralPath $DeviceResultPath)) { throw "Folder not found: $DeviceResultPath" }
        [void]$body.Append((Get-MtWordParagraph -Text 'Devices' -Style Heading1))
        $deviceRows = New-Object System.Collections.Generic.List[object]
        $look = New-Object System.Collections.Generic.List[object]
        foreach ($file in @(Get-ChildItem -LiteralPath $DeviceResultPath -Filter '*.json' -File | Sort-Object Name)) {
            try { $doc = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json } catch { continue }
            if ($null -eq $doc -or $null -eq $doc.PSObject.Properties['Results']) { continue }
            $r = @($doc.Results)
            $deviceRows.Add(@([string]$doc.ComputerName, [string]$doc.RanAt, "$(@($r | Where-Object { $_.Status -eq 'Fail' }).Count)", "$(@($r | Where-Object { $_.Status -eq 'Warning' }).Count)", "$(@($r | Where-Object { $_.Status -eq 'Investigate' }).Count)", "$(@($r | Where-Object { $_.Status -eq 'Pass' }).Count)"))
            foreach ($row in @($r | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Warning' })) {
                $look.Add(@([string]$doc.ComputerName, "$($row.Name) ($($row.Id))", (Get-SctWordStatusCell -Status ([string]$row.Status)), [string]$row.Summary))
            }
        }
        [void]$body.Append((Get-MtWordParagraph -Text "$($deviceRows.Count) device(s) reported."))
        if ($deviceRows.Count -gt 0) {
            [void]$body.Append((Get-MtWordTable -Header 'Computer', 'Ran at', 'Fail', 'Warning', 'Could not be judged', 'Pass' -Row $deviceRows.ToArray() -Width 3600, 3000, 1300, 1300, 2260, 1500 -HeaderFill $AccentColor))
        }
        if ($look.Count -gt 0) {
            [void]$body.Append((Get-MtWordParagraph -Text 'Device findings' -Style Heading2 -KeepNext))
            [void]$body.Append((Get-MtWordTable -Header 'Computer', 'Check', 'Result', 'What was found' -Row $look.ToArray() -Width 2400, 3300, 1500, 5760 -HeaderFill $AccentColor))
        }
    }

    # Closing note
    [void]$body.Append((Get-MtWordParagraph -Text 'About these results' -Style Heading1))
    $unverified = @($rows | Where-Object { -not [bool](Get-SctWordValue -Row $_ -Name 'Verified') }).Count
    [void]$body.Append((Get-MtWordParagraph -Text "$unverified of $($rows.Count) checks have not yet been confirmed against the Configuration Manager console by the toolkit's maintainers. Treat their findings as leads to confirm, not as proof."))
    [void]$body.Append((Get-MtWordParagraph -Text '"Could not be judged" means the check could not read what it needs (access, or a class that is missing); it says nothing about the site yet.' -Style Note))

    $footer = $Title
    if ($PreparedBy) { $footer = "$Title   |   $PreparedBy" }
    Export-MtWordDocument -Path $Path -Body $body.ToString() -AccentColor $AccentColor -FooterText $footer -Landscape
}

Export-ModuleMember -Function Export-SctWordReport
