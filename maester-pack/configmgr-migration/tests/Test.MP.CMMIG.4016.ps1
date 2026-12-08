function Test-CmMigrationGroupPolicyGap {
    <#
    .SYNOPSIS
    Counts the imported Group Policy settings that Intune does not support. Information only.

    .DESCRIPTION
    READS: deviceManagement/groupPolicyMigrationReports (beta): totalSettingsCount and supportedSettingsCount
    per report. The settings themselves are not read (that is one more read per object); the result says where
    to see them.
    DECIDES: nothing. It always passes with severity Info; whether a gap matters is a person's call, setting by
    setting. Skipped when no report has been imported. Investigate when the read fails.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.4016',
        Title = 'Group Policy settings with no Intune equivalent are counted.',
        Product = 'Configuration Manager migration',
        Feature = 'Group Policy',
        Area = 'Replacement coverage',
        ResourceType = 'Tenant',
        Severity = 'Info',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $reports = @(Get-CmMigrationGroupPolicyReport)
        if ($reports.Count -eq 0) {
            Add-MtTestResultDetail -SkippedBecause Custom -SkippedCustomReason 'No Group Policy object has been imported into Group Policy analytics (see test MP.CMMIG.4014).'
            return $null
        }
        $rows = @(foreach ($report in $reports) {
                $gap = [int]$report.totalSettingsCount - [int]$report.supportedSettingsCount
                if ($gap -gt 0) { [pscustomobject]@{ Name = "$($report.displayName)"; Gap = $gap; Linked = ($report.targetedInActiveDirectory -eq $true) } }
            })
        $sum = 0
        foreach ($row in $rows) { $sum += $row.Gap }
        if ($rows.Count -eq 0) {
            Add-MtTestResultDetail -Result "Intune supports every setting in the $($reports.Count) imported Group Policy object(s)."
            return $true
        }
        $text = "$sum setting(s) in $($rows.Count) of $($reports.Count) imported Group Policy object(s) have no Intune equivalent according to Group Policy analytics.`n`n| Group Policy object | Settings without an equivalent | Linked in Active Directory |`n| --- | --- | --- |`n"
        foreach ($row in @($rows | Sort-Object -Property Gap -Descending | Select-Object -First 50)) {
            $linked = 'No'
            if ($row.Linked) { $linked = 'Yes' }
            $text += "| $($row.Name) | $($row.Gap) | $linked |`n"
        }
        $text += "`nTo see the settings themselves: Intune admin center > Devices > Manage devices > Group Policy analytics > select the object's percentage. Decide for each one: no longer needed, covered another way (a script, a Win32 app, a custom profile), or a reason to keep the device on Group Policy for now."
        Add-MtTestResultDetail -Result $text
        return $true
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementConfiguration.Read.All.'
        return $false
    }
}
