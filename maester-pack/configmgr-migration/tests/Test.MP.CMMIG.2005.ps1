function Test-CmMigrationCoManagementSettingsPolicy {
    <#
    .SYNOPSIS
    Shows the co-management settings policies Intune holds for Windows Autopilot devices. Information only.

    .DESCRIPTION
    READS: device enrollment configurations of type deviceComanagementAuthorityConfiguration (the Intune page
    Devices > Enrollment > Windows > Co-management settings) with their assignments.
    DECIDES: nothing. It always passes with severity Info, because the policy is only needed when new Autopilot
    devices should get the Configuration Manager client; an organisation going to Intune only does not want one.
    Whether a missing policy should fail is the maintainer's decision and is still open.
    Investigate when the read fails.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.2005',
        Title = 'Co-management settings policies for Autopilot devices are shown.',
        Product = 'Configuration Manager migration',
        Feature = 'Co-management',
        Area = 'Co-management',
        ResourceType = 'Tenant',
        Severity = 'Info',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $policies = @(Get-CmMigrationEnrollmentConfiguration -Type 'deviceComanagementAuthorityConfiguration')
        $text = "Intune holds $($policies.Count) co-management settings policy(ies)."
        if ($policies.Count -gt 0) {
            $text += "`n`n| Policy | Installs the Configuration Manager client | Assigned to |`n| --- | --- | --- |`n"
            foreach ($policy in $policies) {
                $installs = 'No'
                if ($policy.installConfigurationManagerAgent -eq $true) { $installs = 'Yes' }
                $text += "| $($policy.displayName) | $installs | $((Get-CmMigrationAssignment -InputObject $policy).Text) |`n"
            }
            $text += "`nA policy that installs the client puts new Autopilot devices into co-management. Check that this is still wanted for the stage the migration is in. The client's command line is not shown here because it can name servers."
        }
        else {
            $text += " New Windows Autopilot devices will be managed by Intune alone unless the client is installed another way."
        }
        Add-MtTestResultDetail -Result $text
        return $true
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementServiceConfig.Read.All.'
        return $false
    }
}
