@{
    RootModule           = 'SccmToolkit.psm1'
    ModuleVersion        = '0.11.1'
    GUID                 = '6f0f3a52-8f7e-4a3d-9c57-2b1d4e9a7c10'
    Author               = 'SCCM-Toolkit contributors'
    Copyright            = '(c) SCCM-Toolkit contributors. MIT License.'
    Description          = 'Read-only assessment checks for a Configuration Manager site, for projects moving to co-management or to Intune only.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport    = @(
        'Invoke-SctAssessment'
        'Test-SctSiteVersion'
        'Test-SctCoManagement'
        'Test-SctClientPush'
        'Test-SctInactiveClient'
        'Test-SctClientOperatingSystem'
        'Test-SctSiteBackupTask'
        'Test-SctSoftwareUpdatePoint'
        'Test-SctApplication'
        'Test-SctTaskSequence'
        'Test-SctClientPushAccount'
        'Test-SctNetworkAccessAccount'
        'Test-SctDiscoveryMethod'
        'Test-SctCoMgmtWorkload'
        'Test-SctCoManagedDevice'
        'Test-SctDeviceJoinState'
        'Test-SctCloudManagementGateway'
        'Test-SctPxePassword'
        'Test-SctBootImageCommandSupport'
        'Test-SctAdministrator'
        'Test-SctForest'
        'Test-SctComponentStatus'
        'Test-SctSiteSystemStatus'
        'Test-SctUpdateSync'
        'Test-SctBoundaryWithoutGroup'
        'Test-SctBoundaryGroup'
        'Test-SctIncrementalCollection'
        'Test-SctCollectionVariable'
        'Test-SctAutoDeploymentRule'
        'Test-SctPackage'
        'Test-SctDeployment'
        'Test-SctContentDistribution'
        'Test-SctAccess'
        'Test-SctSiteServerDisk'
        'Test-SctSiteServerAdministrator'
        'Get-SctCheck'
        'Export-SctResult'
        'Import-SctResult'
        'Compare-SctResult'
        'Export-SctHtmlReport'
        'Get-SctSiteCode'
        'Get-SctSupportTable'
        'ConvertFrom-SctCoMgmtWorkloadFlag'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
    PrivateData          = @{
        PSData = @{
            Tags       = @('ConfigMgr', 'SCCM', 'MECM', 'Assessment', 'CoManagement', 'Pester')
            LicenseUri = 'https://opensource.org/licenses/MIT'
        }
    }
}
