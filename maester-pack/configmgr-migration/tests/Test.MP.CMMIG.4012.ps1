function Test-CmMigrationAntivirusPolicy {
    <#
    .SYNOPSIS
    Does Intune hold an assigned endpoint security antivirus policy for Windows?

    .DESCRIPTION
    READS: settings catalog policies whose template family is endpointSecurityAntivirus (the Intune page
    Endpoint security > Antivirus), for Windows, with their assignments.
    DECIDES: Passed when at least one is assigned. Failed when none is (the pack's rule: ran and nothing
    configured = Failed). Investigate when the read fails.
    NOT READ: older antivirus policies kept as "intents", security baselines, and antivirus settings placed in
    an ordinary settings catalog policy. The result says so.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.4012',
        Title = 'A Windows antivirus policy exists in Intune and is assigned.',
        Product = 'Configuration Manager migration',
        Feature = 'Endpoint protection',
        Area = 'Replacement coverage',
        ResourceType = 'Tenant',
        Severity = 'Medium',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    # Verdict rule: could not run = Investigate (catch below); ran and nothing configured = Failed.
    try {
        $policies = @(Invoke-MtGraphRequest -RelativeUri 'deviceManagement/configurationPolicies' -ApiVersion beta -QueryParameters @{ '$expand' = 'assignments' } |
                Where-Object { "$($_.templateReference.templateFamily)" -eq 'endpointSecurityAntivirus' -and "$($_.platforms)" -like '*windows10*' })
        $rows = @(foreach ($policy in $policies) { [pscustomobject]@{ Name = "$($policy.name)"; Assignment = (Get-CmMigrationAssignment -InputObject $policy) } })
        $assigned = @($rows | Where-Object { $_.Assignment.Assigned })
        $text = ''
        if ($rows.Count -gt 0) {
            $text = "`n`n| Antivirus policy | Assigned to |`n| --- | --- |`n" + (($rows | ForEach-Object { "| $($_.Name) | $($_.Assignment.Text) |" }) -join "`n")
        }
        $note = "`n`nNot read by this test: older antivirus policies made before the settings catalog, security baselines, and antivirus settings inside an ordinary configuration policy."
        if ($assigned.Count -gt 0) {
            Add-MtTestResultDetail -Result ("Well done. $($assigned.Count) of $($rows.Count) Windows antivirus policies are assigned." + $text + $note)
            return $true
        }
        Add-MtTestResultDetail -Result ("No Windows antivirus policy is assigned ($($rows.Count) exist). Nothing found in Intune replaces the site's antimalware policies once the Endpoint Protection workload moves." + $text + $note)
        return $false
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementConfiguration.Read.All.'
        return $false
    }
}
