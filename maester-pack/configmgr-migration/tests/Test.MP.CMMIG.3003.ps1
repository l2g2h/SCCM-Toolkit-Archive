function Test-CmMigrationCloudKerberosTrust {
    <#
    .SYNOPSIS
    Looks for an assigned Intune policy that turns on Windows Hello for Business cloud Kerberos trust.

    .DESCRIPTION
    READS: settings catalog policies for Windows (each policy's settings, read one policy at a time as the
    reference projects do) and custom device configuration profiles (their OMA-URI rows).
    LOOKS FOR: the setting "Use Cloud Trust For On Prem Auth" set to true. In the settings catalog its definition
    id ends in usecloudtrustforonpremauth; in a custom profile the OMA-URI ends in UseCloudTrustForOnPremAuth.
    DECIDES: Passed when at least one such policy is assigned. Investigate when none is found or none is
    assigned, because Group Policy can set the same thing and wins over Intune, and Graph cannot see Group
    Policy or the Kerberos server object in Active Directory. Investigate when the read fails.
    Device check SCT.DEV.019 in the same repository reads the proof on a device.
    #>
    [MaesterTest(
        Id = 'MP.CMMIG.3003',
        Title = 'An assigned Intune policy turns on cloud Kerberos trust for Windows Hello for Business.',
        Product = 'Configuration Manager migration',
        Feature = 'Windows Hello for Business',
        Area = 'Identity',
        ResourceType = 'Tenant',
        Severity = 'Medium',
        Service = 'Graph'
    )]
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    # Verdict rule: could not run = Investigate (catch below). "None found" is also Investigate here, by the
    # maintainer's decision, because Group Policy may be doing the job where Graph cannot see it.
    try {
        $found = @()
        $catalog = @(Invoke-MtGraphRequest -RelativeUri 'deviceManagement/configurationPolicies' -ApiVersion beta -QueryParameters @{ '$expand' = 'assignments' } |
                Where-Object { "$($_.platforms)" -like '*windows10*' })
        foreach ($policy in $catalog) {
            $settings = @(Invoke-MtGraphRequest -RelativeUri "deviceManagement/configurationPolicies('$($policy.id)')/settings" -ApiVersion beta)
            $json = ($settings | ConvertTo-Json -Depth 20 -Compress)
            if ("$json" -match 'passportforwork_[^"]*usecloudtrustforonpremauth_true') {
                $found += [pscustomobject]@{ Name = "$($policy.name)"; Kind = 'Settings catalog'; Assignment = (Get-CmMigrationAssignment -InputObject $policy) }
            }
        }
        $custom = @(Invoke-MtGraphRequest -RelativeUri 'deviceManagement/deviceConfigurations' -ApiVersion beta -QueryParameters @{ '$expand' = 'assignments' } |
                Where-Object { "$($_.'@odata.type')" -like '*windows10CustomConfiguration' })
        foreach ($policy in $custom) {
            foreach ($row in @($policy.omaSettings)) {
                if ("$($row.omaUri)" -like '*PassportForWork*UseCloudTrustForOnPremAuth' -and "$($row.value)" -eq 'True') {
                    $found += [pscustomobject]@{ Name = "$($policy.displayName)"; Kind = 'Custom profile'; Assignment = (Get-CmMigrationAssignment -InputObject $policy) }
                }
            }
        }
        $assigned = @($found | Where-Object { $_.Assignment.Assigned })
        $table = ''
        if ($found.Count -gt 0) {
            $table = "`n`n| Policy | Kind | Assigned to |`n| --- | --- | --- |`n"
            foreach ($item in $found) { $table += "| $($item.Name) | $($item.Kind) | $($item.Assignment.Text) |`n" }
        }
        $proof = "`n`nProof on a device: run ``dsregcmd /status`` as the signed-in user and look for ``CloudTgt : YES`` (device check SCT.DEV.019 reads it)."
        if ($assigned.Count -gt 0) {
            Add-MtTestResultDetail -Result ("$($assigned.Count) assigned Intune policy(ies) turn on cloud Kerberos trust." + $table + "`nGroup Policy wins over Intune where both set it, and the Kerberos server object in Active Directory is not visible here." + $proof)
            return $true
        }
        $lead = "No Intune policy turns on cloud Kerberos trust ($($catalog.Count) Windows settings catalog policies and $($custom.Count) custom profiles were read)."
        if ($found.Count -gt 0) { $lead = "$($found.Count) Intune policy(ies) turn on cloud Kerberos trust, but none is assigned." }
        Add-MtTestResultDetail -Investigate -Result ($lead + $table + "`nThis is not a failure by itself: Group Policy can turn it on, and this test cannot see Group Policy. Check the Windows Hello for Business Group Policy setting 'Use cloud Kerberos trust for on-premises authentication', or decide that the organisation does not need on-premises sign-on from Windows Hello for Business." + $proof)
        return $false
    }
    catch {
        Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint 'The read needs DeviceManagementConfiguration.Read.All.'
        return $false
    }
}
