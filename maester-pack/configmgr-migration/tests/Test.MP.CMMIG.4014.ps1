function Test-CmMigrationGroupPolicyReport {
    <#
    .SYNOPSIS
    Has any Group Policy object been imported into Intune Group Policy analytics?

    .DESCRIPTION
    READS: deviceManagement/groupPolicyMigrationReports (beta).
    DECIDES: Passed when at least one report exists. Investigate when none does: the question "do the Group
    Policy settings have an Intune equivalent" has then simply not been asked yet, which is an open item for a
    person and not a fault in the tenant. Investigate when the read fails.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.4014',
        Title = 'Group Policy objects have been imported into Group Policy analytics.',
        Product = 'Configuration Manager migration',
        Feature = 'Group Policy',
        Area = 'Replacement coverage',
        ResourceType = 'Tenant',
        Severity = 'Low',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $reports = @(Get-CmMigrationGroupPolicyReport)
        if ($reports.Count -gt 0) {
            $inUse = @($reports | Where-Object { $_.targetedInActiveDirectory -eq $true }).Count
            Add-MtTestResultDetail -Result "$($reports.Count) Group Policy object(s) have been imported into Group Policy analytics; $inUse of them were linked in Active Directory when exported. Tests 4015 and 4016 show how much of them Intune supports."
            return $true
        }
        Add-MtTestResultDetail -Investigate -Result "No Group Policy object has been imported into Group Policy analytics, so Intune cannot yet say which Group Policy settings it supports. To find out: export each Group Policy object as XML (Group Policy Management console > right-click the object > Save Report) and import it in Intune (Devices > Manage devices > Group Policy analytics)."
        return $false
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementConfiguration.Read.All.'
        return $false
    }
}
