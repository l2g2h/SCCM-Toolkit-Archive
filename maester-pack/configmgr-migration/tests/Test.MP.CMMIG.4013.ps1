function Test-CmMigrationScriptInventory {
    <#
    .SYNOPSIS
    Counts the PowerShell scripts and Remediations Intune holds for Windows and how many are assigned. Information only.

    .DESCRIPTION
    READS: platform scripts (deviceManagementScripts) and Remediations (deviceHealthScripts) with their
    assignments. Remediations published by Microsoft itself are left out of the count.
    DECIDES: nothing. It always passes with severity Info; there is no right number.
    Investigate when the read fails. Script names and contents are not shown.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.4013',
        Title = 'PowerShell scripts and Remediations in Intune are counted.',
        Product = 'Configuration Manager migration',
        Feature = 'Scripts',
        Area = 'Replacement coverage',
        ResourceType = 'Tenant',
        Severity = 'Info',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $scripts = @(Invoke-MtGraphRequest -RelativeUri 'deviceManagement/deviceManagementScripts' -ApiVersion beta -QueryParameters @{ '$expand' = 'assignments' })
        $health = @(Invoke-MtGraphRequest -RelativeUri 'deviceManagement/deviceHealthScripts' -ApiVersion beta -QueryParameters @{ '$expand' = 'assignments' } |
                Where-Object { $_.isGlobalScript -ne $true -and "$($_.publisher)" -ne 'Microsoft' })
        $scriptsAssigned = @($scripts | Where-Object { (Get-CmMigrationAssignment -InputObject $_).Assigned }).Count
        $healthAssigned = @($health | Where-Object { (Get-CmMigrationAssignment -InputObject $_).Assigned }).Count
        $text = "Scripts in Intune for Windows:`n`n| Kind | Count | Assigned |`n| --- | --- | --- |`n"
        $text += "| Platform scripts (run once) | $($scripts.Count) | $scriptsAssigned |`n"
        $text += "| Remediations (detect and fix, on a schedule) | $($health.Count) | $healthAssigned |`n"
        $text += "`nThese are the cloud counterparts of Configuration Manager's Run Scripts and of configuration items that run a script. Set the numbers against what the site holds. Remediations published by Microsoft are not counted."
        Add-MtTestResultDetail -Result $text
        return $true
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementScripts.Read.All.'
        return $false
    }
}
