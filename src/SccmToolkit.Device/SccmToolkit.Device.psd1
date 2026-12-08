@{
    RootModule           = 'SccmToolkit.Device.psm1'
    ModuleVersion        = '0.4.0'
    GUID                 = 'b0a6c1de-4f1b-4c0a-9a55-7d2e1c3f8a21'
    Author               = 'SCCM-Toolkit contributors'
    Copyright            = '(c) SCCM-Toolkit contributors. MIT License.'
    Description          = 'Checks that run on a Windows device (Configuration Manager client health, co-management, join state, certificates, readiness to remove the client) and repairs that run only when named.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport    = @(
        'Invoke-SctDeviceCheck'
        'Export-SctDeviceScript'
        'Export-SctDeviceReport'
        'Get-SctDeviceCheck'
        'Get-SctDeviceRepair'
        'Get-SctDeviceSummaryLine'
        'Test-SctDeviceClientVersion'
        'Test-SctDeviceClientService'
        'Test-SctDeviceWmiRepository'
        'Test-SctDeviceSiteAssignment'
        'Test-SctDeviceDependentService'
        'Test-SctDeviceHardwareInventory'
        'Test-SctDeviceProvisioningMode'
        'Test-SctDeviceClientCache'
        'Test-SctDevicePendingRestart'
        'Test-SctDeviceDiskSpace'
        'Test-SctDeviceCoManagement'
        'Test-SctDeviceMdmEnrollment'
        'Test-SctDeviceJoinState'
        'Test-SctDeviceCertificate'
        'Test-SctDeviceUpdateSource'
        'Test-SctDeviceIntuneExtension'
        'Test-SctDeviceClientRemnant'
        'Test-SctDeviceDnsRecord'
        'Test-SctDeviceCloudKerberosTicket'
        'Test-SctDeviceLastRestart'
        'Test-SctDeviceDriverProblem'
        'Test-SctDeviceClientLogSize'
        'Test-SctDeviceUpdateScanAge'
    )
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
    PrivateData          = @{ PSData = @{ Tags = @('ConfigMgr', 'SCCM', 'Intune', 'ClientHealth'); LicenseUri = 'https://github.com/l2g2h/SCCM-Toolkit/blob/main/LICENSE'; ProjectUri = 'https://github.com/l2g2h/SCCM-Toolkit' } }
}
