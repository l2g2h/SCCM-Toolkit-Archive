function Get-CmMigrationGroupPolicyReport {
    <#
    .SYNOPSIS
    Returns the Group Policy objects imported into Intune's Group Policy analytics.

    .DESCRIPTION
    One read of deviceManagement/groupPolicyMigrationReports (beta), through Maester's session cache. Tests
    4014, 4015 and 4016 use it. Each report is one imported Group Policy object with Microsoft's own counts:
    totalSettingsCount, supportedSettingsCount, supportedSettingsPercent, migrationReadiness and
    targetedInActiveDirectory.

    Needs the Graph permission DeviceManagementConfiguration.Read.All.

    .OUTPUTS
    groupPolicyMigrationReport objects.

    .LINK
    https://learn.microsoft.com/graph/api/intune-gpanalyticsservice-grouppolicymigrationreport-list?view=graph-rest-beta
    #>
    [CmdletBinding()]
    [OutputType([object[]])]
    param()
    @(Invoke-MtGraphRequest -RelativeUri 'deviceManagement/groupPolicyMigrationReports' -ApiVersion beta)
}
