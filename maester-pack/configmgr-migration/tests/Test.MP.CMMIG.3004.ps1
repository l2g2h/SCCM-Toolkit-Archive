function Test-CmMigrationSyncedUser {
    <#
    .SYNOPSIS
    Shows whether the directory still synchronises from Active Directory and how many users come from it. Information only.

    .DESCRIPTION
    READS: the organization object (onPremisesSyncEnabled, onPremisesLastSyncDateTime) and the users whose
    onPremisesSyncEnabled is true (ids only, counted).
    DECIDES: nothing. It always passes with severity Info: synchronised users are normal during a migration.
    Investigate when the read fails.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.3004',
        Title = 'Users synchronised from Active Directory are counted.',
        Product = 'Configuration Manager migration',
        Feature = 'Identity',
        Area = 'Identity',
        ResourceType = 'Tenant',
        Severity = 'Info',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $organization = @(Invoke-MtGraphRequest -RelativeUri 'organization' -Select 'id', 'onPremisesSyncEnabled', 'onPremisesLastSyncDateTime') | Select-Object -First 1
        $synced = @(Invoke-MtGraphRequest -RelativeUri 'users' -Filter 'onPremisesSyncEnabled eq true' -Select 'id')
        $syncOn = ($null -ne $organization -and $organization.onPremisesSyncEnabled -eq $true)
        $last = 'never or not reported'
        if ($null -ne $organization -and $organization.onPremisesLastSyncDateTime) { $last = ([datetime]$organization.onPremisesLastSyncDateTime).ToUniversalTime().ToString('yyyy-MM-dd') + ' (UTC)' }
        $state = 'off'
        if ($syncOn) { $state = 'on' }
        $text = "Directory synchronisation from Active Directory is **$state**.`n`n| What | Value |`n| --- | --- |`n| Last synchronisation | $last |`n| Users synchronised from Active Directory | $($synced.Count) |`n"
        if ($synced.Count -gt 0) {
            $text += "`nThese accounts are mastered in Active Directory: their passwords, groups and attributes are still managed there. Retiring Active Directory means converting them to cloud accounts first. Devices are a separate question (tests 3001 and 3005)."
        }
        Add-MtTestResultDetail -Result $text
        return $true
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs Organization.Read.All and User.Read.All.'
        return $false
    }
}
