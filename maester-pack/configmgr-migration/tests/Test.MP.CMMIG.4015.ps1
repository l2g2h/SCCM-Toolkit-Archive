function Test-CmMigrationGroupPolicySupport {
    <#
    .SYNOPSIS
    Shows, for each imported Group Policy object, the share of its settings Intune supports. Information only.

    .DESCRIPTION
    READS: deviceManagement/groupPolicyMigrationReports (beta): displayName, migrationReadiness,
    totalSettingsCount, supportedSettingsCount, supportedSettingsPercent, targetedInActiveDirectory.
    DECIDES: nothing. It always passes with severity Info; no pass mark has been decided.
    Skipped when no report has been imported. Investigate when the read fails.
    At most 50 objects are listed, lowest share first; the rest are counted.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.4015',
        Title = 'Imported Group Policy objects are shown with the share of settings Intune supports.',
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
        $total = 0; $supported = 0
        foreach ($report in $reports) { $total += [int]$report.totalSettingsCount; $supported += [int]$report.supportedSettingsCount }
        $overall = 0
        if ($total -gt 0) { $overall = [math]::Round(100 * $supported / $total, 1) }
        $text = "Intune supports $supported of $total settings ($overall%) across $($reports.Count) imported Group Policy object(s).`n`n| Group Policy object | Settings | Supported | Share | Readiness | Linked in Active Directory |`n| --- | --- | --- | --- | --- | --- |`n"
        $shown = @($reports | Sort-Object -Property @{ Expression = { [double]$_.supportedSettingsPercent } } | Select-Object -First 50)
        foreach ($report in $shown) {
            $linked = 'No'
            if ($report.targetedInActiveDirectory -eq $true) { $linked = 'Yes' }
            $text += "| $($report.displayName) | $($report.totalSettingsCount) | $($report.supportedSettingsCount) | $($report.supportedSettingsPercent)% | $($report.migrationReadiness) | $linked |`n"
        }
        if ($reports.Count -gt $shown.Count) { $text += "`n$($reports.Count - $shown.Count) more object(s) are not listed." }
        $text += "`nA setting Intune does not support is not always a problem: many are obsolete. Test 4016 counts them; the list itself is in Intune under Group Policy analytics."
        Add-MtTestResultDetail -Result $text
        return $true
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementConfiguration.Read.All.'
        return $false
    }
}
