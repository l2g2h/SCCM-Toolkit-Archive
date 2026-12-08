function Add-CmMigrationCouldNotRun {
    <#
    .SYNOPSIS
    Reports that a test could not run, as Investigate with the reason.

    .DESCRIPTION
    The pack's verdict rule, decided by the maintainer:
      - A test that COULD NOT RUN (a permission is missing, a read failed, something went wrong in the script)
        ends as Investigate, with the reason. It says nothing about the tenant, so it must not pass or fail.
      - A test that RAN and found nothing configured ends as Failed.
    Every new-code test wraps its work in try / catch and calls this from the catch.

    .PARAMETER ErrorRecord
    The error that stopped the test ($_ in a catch block).

    .PARAMETER Hint
    Optional. What to check by hand, or which permission the read needs.

    .OUTPUTS
    Nothing. The calling test returns $false after calling this.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $ErrorRecord,
        [string] $Hint
    )
    # A skip is not a failure to run. Maester (and Pester) skip a test by THROWING, so a test that calls
    # Add-MtTestResultDetail -SkippedBecause inside its try block lands here. Pass the skip on untouched;
    # found 2026-12-08: without this, "nothing to judge" rows showed as Investigate.
    $errorId = ''
    if ($ErrorRecord -is [System.Management.Automation.ErrorRecord]) { $errorId = "$($ErrorRecord.FullyQualifiedErrorId)" }
    if ($errorId -like 'PesterTestSkipped*' -or $errorId -like 'PesterTestInconclusive*' -or $errorId -like 'PesterTestPending*' -or $errorId -like 'MaesterTestSkipped*') {
        throw $ErrorRecord
    }
    $message = "$($ErrorRecord.Exception.Message)".Trim()
    $text = "This test could not run, so it says nothing about the tenant yet. Reason: $message"
    if ($message -match 'Forbidden|403|Authorization|Insufficient privileges|AccessDenied') {
        $text += "`n`nThis looks like a missing permission. Sign in again with the permissions listed in the pack's README, or ask an administrator to consent to them."
    }
    if ($Hint) { $text += "`n`n$Hint" }
    Add-MtTestResultDetail -Investigate -Result $text
}
