function Test-CmMigrationHybridJoinedDevice {
    <#
    .SYNOPSIS
    Are enabled Windows devices still Microsoft Entra hybrid joined?

    .DESCRIPTION
    READS: Windows device objects in Microsoft Entra ID (trustType, accountEnabled).
    DECIDES: Passed when no enabled Windows device is hybrid joined. Investigate with the count when some are,
    the pack's present convention for "ran and found devices to look at" (still an open decision).
    Skipped when the directory holds no enabled Windows device objects. Investigate when the read fails.
    Test 3001 shows all join types as numbers; this one gives the verdict.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.3005',
        Title = 'No enabled Windows device is still Microsoft Entra hybrid joined.',
        Product = 'Configuration Manager migration',
        Feature = 'Identity',
        Area = 'Identity',
        ResourceType = 'Tenant',
        Severity = 'Medium',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $devices = @(Get-CmMigrationEntraDevice | Where-Object { $_.accountEnabled -ne $false })
        if ($devices.Count -eq 0) {
            Add-MtTestResultDetail -SkippedBecause Custom -SkippedCustomReason 'Microsoft Entra ID holds no enabled Windows device objects.'
            return $null
        }
        $hybrid = @($devices | Where-Object { "$($_.trustType)" -eq 'ServerAd' })
        if ($hybrid.Count -eq 0) {
            Add-MtTestResultDetail -Result "Well done. None of the $($devices.Count) enabled Windows devices is Microsoft Entra hybrid joined."
            return $true
        }
        $percent = [math]::Round(100 * $hybrid.Count / $devices.Count, 1)
        Add-MtTestResultDetail -Investigate -Result "$($hybrid.Count) of $($devices.Count) enabled Windows devices ($percent%) are Microsoft Entra hybrid joined. Each still needs a domain controller to sign in for the first time and to get Group Policy. A hybrid joined device cannot be converted in place: it is provisioned again as Microsoft Entra joined (reset, Autopilot, or a migration tool). Device names are not listed; filter the Devices list in the Entra admin center by join type."
        return $false
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs Device.Read.All.'
        return $false
    }
}
