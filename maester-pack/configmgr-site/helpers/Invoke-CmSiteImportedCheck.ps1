function Invoke-CmSiteImportedCheck {
    <#
    .SYNOPSIS
    Reports one imported site check as a Maester result. Every generated test calls this.

    .DESCRIPTION
    THE MAPPING (maintainer's decision 2026-12-08, "utilize Maester's system fully"; a review item after the
    first live runs):
      Pass         -> Passed
      Fail         -> Failed, text starts "Fail:"
      Warning      -> Failed, text starts "Warning:"  (both are decided findings; Maester keeps Investigate for
                      what a person has to decide)
      Info         -> Passed, with severity Info for this row
      Investigate  -> Investigate (the toolkit could not judge, or could not run the check)
      Skipped      -> Skipped (nothing to judge)
      not in file  -> Skipped, saying the check is not in the imported run
      no file      -> Investigate: the test could not run
    Severity is set here for every row: the check's Priority, or Info for an Info row.
    The result text carries the check's summary, when the assessment ran, the toolkit version, whether the
    check has been compared with the console, and its source link. The row's Data is NOT shown: it can hold
    server and account names in bulk.

    .PARAMETER Id
    The site check's Id, for example SCT.SITE.001.

    .PARAMETER Priority
    The check's priority from the module's check list, written into each generated test. It becomes the row's
    severity, except for an Info row. The test's attribute carries no severity, because Maester would let it win
    over the one given here.

    .OUTPUTS
    $true, $false, or nothing after a skip.
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [string] $Id,
        [ValidateSet('High', 'Medium', 'Low')] [string] $Priority = 'Medium'
    )
    $run = Get-CmSiteResult
    if ($run.Error) {
        Add-MtTestResultDetail -Investigate -Severity $Priority -Result "This test could not run, so it says nothing about the site yet. $($run.Error)"
        return $false
    }
    if (-not $run.Rows.ContainsKey($Id)) {
        Add-MtTestResultDetail -SkippedBecause Custom -SkippedCustomReason "Check $Id is not in the imported assessment (toolkit $($run.ModuleVersion), run $($run.GeneratedAt)). Run a newer assessment to include it."
        return $null
    }
    $row = $run.Rows[$Id]
    $status = "$($row.Status)"
    $summary = "$($row.Summary)".Trim()
    $names = @($row.PSObject.Properties.Name)
    $foot = "`n`n| | |`n| --- | --- |`n| Site check | $Id |`n| Assessment ran | $($run.GeneratedAt) |`n| Toolkit version | $($run.ModuleVersion) |`n"
    if ($names -contains 'Priority' -and $row.Priority) { $foot += "| Priority | $($row.Priority) |`n" }
    if ($names -contains 'Verified') {
        $verified = 'No'
        if ($row.Verified -eq $true) { $verified = "Yes, on $($row.VerifiedOn)" }
        $foot += "| Compared with the console | $verified |`n"
    }
    if ($names -contains 'Source' -and $row.Source) { $foot += "| Source | $($row.Source) |`n" }

    if ($status -eq 'Skipped') {
        Add-MtTestResultDetail -SkippedBecause Custom -SkippedCustomReason "$summary (site check $Id, run $($run.GeneratedAt))"
        return $null
    }
    if ($status -eq 'Investigate') {
        Add-MtTestResultDetail -Investigate -Severity $Priority -Result ("Investigate: $summary" + $foot)
        return $false
    }
    if ($status -eq 'Info') {
        Add-MtTestResultDetail -Severity 'Info' -Result ("Info: $summary" + $foot)
        return $true
    }
    if ($status -eq 'Pass') {
        Add-MtTestResultDetail -Severity $Priority -Result ("Pass: $summary" + $foot)
        return $true
    }
    if ($status -eq 'Fail' -or $status -eq 'Warning') {
        Add-MtTestResultDetail -Severity $Priority -Result ("${status}: $summary" + $foot)
        return $false
    }
    Add-MtTestResultDetail -Investigate -Result ("The imported row has a status this pack does not know: '$status'. $summary" + $foot)
    return $false
}
