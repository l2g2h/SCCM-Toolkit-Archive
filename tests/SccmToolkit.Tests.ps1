# Unit tests. They never contact a site: every read is replaced with made-up Contoso data.
# Run: Invoke-Pester -Path .\tests

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit\SccmToolkit.psd1') -Force
}

Describe 'Test-SctSiteVersion' {
    It 'passes for a supported version' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.9141.1000'; BuildNumber = 9141; Type = 2 } }
        $r = Test-SctSiteVersion -SiteCode CON -AsOf ([datetime]'2026-12-04')
        $r.Status | Should -Be 'Pass'
        $r.Data.Release | Should -Be '2509'
    }
    It 'warns inside the warning window' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.9141.1000'; BuildNumber = 9141; Type = 2 } }
        $r = Test-SctSiteVersion -SiteCode CON -AsOf ([datetime]'2027-04-01')
        $r.Status | Should -Be 'Warning'
        $r.Data.DaysLeft | Should -Be 41
    }
    It 'fails for a version past its support end date' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.9132.1000'; BuildNumber = 9132; Type = 2 } }
        (Test-SctSiteVersion -SiteCode CON -AsOf ([datetime]'2026-12-04')).Status | Should -Be 'Fail'
    }
    It 'fails for an old build that is not in the table' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.8968.1000'; BuildNumber = 8968; Type = 2 } }
        (Test-SctSiteVersion -SiteCode CON).Status | Should -Be 'Fail'
    }
    It 'returns Info for a build newer than the table' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.9999.1000'; BuildNumber = 9999; Type = 2 } }
        (Test-SctSiteVersion -SiteCode CON).Status | Should -Be 'Info'
    }
    It 'returns Investigate when the site is not found' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctSiteVersion -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctCoManagement' {
    It 'reports not configured when there are no policies' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctCoManagement -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Summary | Should -Match 'not configured'
    }
    It 'reports production enabled and counts assigned pilot policies' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ LocalizedDisplayName = 'CoMgmtSettingsProd'; IsAssigned = $true }
            [pscustomobject]@{ LocalizedDisplayName = 'CoMgmtSettingsPilotAutoEnroll'; IsAssigned = $true }
            [pscustomobject]@{ LocalizedDisplayName = 'CoMgmtSettingsPilotCP'; IsAssigned = $false }
        }
        $r = Test-SctCoManagement -SiteCode CON
        $r.Summary | Should -Match 'enabled for production'
        $r.Summary | Should -Match 'pilot policies: 1'
        $r.Data.Count | Should -Be 3
    }
}

Describe 'Test-SctClientPush' {
    It 'passes when automatic push is off and NTLM fallback is not allowed (value 2)' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'Inactive' }
            [pscustomobject]@{ PropertyName = 'ENABLEKERBEROSCHECK'; Value = 2; Value1 = '' }
        }
        $r = Test-SctClientPush -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.NtlmFallbackAllowed | Should -BeFalse
    }
    It 'warns when automatic push is on, without mentioning NTLM when fallback is off (the lab site, as the console shows it)' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'Active' }
            [pscustomobject]@{ PropertyName = 'ENABLEKERBEROSCHECK'; Value = 2; Value1 = '' }
        }
        $r = Test-SctClientPush -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.NtlmFallbackAllowed | Should -Be $false
        $r.Summary | Should -Not -Match 'NTLM'
    }
    It 'warns when NTLM fallback is allowed (value 3)' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'Inactive' }
            [pscustomobject]@{ PropertyName = 'ENABLEKERBEROSCHECK'; Value = 3; Value1 = '' }
        }
        $r = Test-SctClientPush -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Summary | Should -Match 'NTLM'
    }
    It 'leaves NTLM fallback unknown for a value it does not know' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'Inactive' }
            [pscustomobject]@{ PropertyName = 'ENABLEKERBEROSCHECK'; Value = 0; Value1 = '' }
        }
        $r = Test-SctClientPush -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $null -eq $r.Data.NtlmFallbackAllowed | Should -Be $true
    }
    It 'returns Investigate when the setting is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctClientPush -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctInactiveClient' {
    It 'passes under the limit' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ClientsTotal = 200; ClientsActive = 190; ClientsInactive = 10 } }
        $r = Test-SctInactiveClient -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.InactivePercent | Should -Be 5
    }
    It 'warns over the limit' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ClientsTotal = 200; ClientsActive = 150; ClientsInactive = 50 } }
        (Test-SctInactiveClient -SiteCode CON).Status | Should -Be 'Warning'
    }
    It 'returns Info when the site has no clients' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ClientsTotal = 0; ClientsActive = 0; ClientsInactive = 0 } }
        (Test-SctInactiveClient -SiteCode CON).Status | Should -Be 'Info'
    }
    It 'counts clients as active plus inactive, not as the members of the collection' {
        # The shape seen on the first live run: 10 devices in All Systems, 2 of them clients.
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ClientsTotal = 10; ClientsActive = 2; ClientsInactive = 0 } }
        $r = Test-SctInactiveClient -SiteCode CON
        $r.Data.Total | Should -Be 2
        $r.Data.Members | Should -Be 10
        $r.Summary | Should -Match '0 of 2 clients'
        $r.Summary | Should -Match '8 more devices in the collection have no client'
    }
    It 'does not let devices without a client hide inactive clients' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ClientsTotal = 100; ClientsActive = 6; ClientsInactive = 4 } }
        $r = Test-SctInactiveClient -SiteCode CON
        $r.Data.InactivePercent | Should -Be 40
        $r.Status | Should -Be 'Warning'
    }
}

Describe 'ConvertFrom-SctCoMgmtWorkloadFlag' {
    It 'decodes combined flags' {
        $names = ConvertFrom-SctCoMgmtWorkloadFlag -Value (2 + 16 + 64)
        $names | Should -Be @('Compliance policies', 'Windows Update policies', 'Client apps')
    }
    It 'returns nothing for the base value' {
        (ConvertFrom-SctCoMgmtWorkloadFlag -Value 1).Count | Should -Be 0
    }
}

Describe 'Invoke-SctAssessment' {
    It 'returns one row per check and turns a failed read into an Investigate row' {
        Mock -ModuleName SccmToolkit Get-SctCimData { throw 'Access denied' }
        # 3>$null: the run warns about the checks it skips; that warning is tested further down.
        $rows = @(Invoke-SctAssessment -SiteCode CON 3>$null)
        $rows.Count | Should -Be (Get-SctCheck).Count
        $rows[0].Priority | Should -Not -BeNullOrEmpty
        # Every check is Investigate; the two that read Windows on the server say "Could not run".
        @($rows | Where-Object { $_.Status -ne 'Investigate' }).Count | Should -Be 0
        @($rows | Where-Object { $_.Summary -like 'Could not run:*' }).Count | Should -Be 2
    }
}

Describe 'Test-SctClientOperatingSystem' {
    It 'counts servers, workstations and other clients' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ResourceId = 1; OperatingSystemNameandVersion = 'Microsoft Windows NT Workstation 10.0' }
            [pscustomobject]@{ ResourceId = 2; OperatingSystemNameandVersion = 'Microsoft Windows NT Workstation 10.0 (Tablet Edition)' }
            [pscustomobject]@{ ResourceId = 3; OperatingSystemNameandVersion = 'Microsoft Windows NT Server 10.0' }
            [pscustomobject]@{ ResourceId = 4; OperatingSystemNameandVersion = $null }
        }
        $r = Test-SctClientOperatingSystem -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Workstations | Should -Be 2
        $r.Data.Servers | Should -Be 1
        $r.Data.Other | Should -Be 1
        $r.Summary | Should -Match 'Servers need their own plan'
    }
    It 'reports a site with no clients' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctClientOperatingSystem -SiteCode CON).Summary | Should -Match 'no client records'
    }
}

Describe 'Test-SctApplication' {
    It 'counts deployed, retired and superseded applications' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CI_ID = 1; IsDeployed = $true; IsExpired = $false; IsSuperseded = $false; NumberOfDeploymentTypes = 2 }
            [pscustomobject]@{ CI_ID = 2; IsDeployed = $false; IsExpired = $true; IsSuperseded = $false; NumberOfDeploymentTypes = 1 }
            [pscustomobject]@{ CI_ID = 3; IsDeployed = $true; IsExpired = $false; IsSuperseded = $true; NumberOfDeploymentTypes = 1 }
        }
        $r = Test-SctApplication -SiteCode CON
        $r.Data.Total | Should -Be 3
        $r.Data.Deployed | Should -Be 2
        $r.Data.Retired | Should -Be 1
        $r.Data.Superseded | Should -Be 1
        $r.Data.DeploymentTypes | Should -Be 4
    }
    It 'handles a site with no applications' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctApplication -SiteCode CON).Data.Total | Should -Be 0
    }
}

Describe 'Test-SctTaskSequence' {
    It 'separates task sequences with and without a boot image' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PackageID = 'CON00001'; BootImageID = 'CON00005' }
            [pscustomobject]@{ PackageID = 'CON00002'; BootImageID = '' }
            [pscustomobject]@{ PackageID = 'CON00003'; BootImageID = $null }
        }
        $r = Test-SctTaskSequence -SiteCode CON
        $r.Data.Total | Should -Be 3
        $r.Data.WithBootImage | Should -Be 1
        $r.Data.WithoutBootImage | Should -Be 2
    }
}

Describe 'Test-SctSoftwareUpdatePoint' {
    It 'lists each update point server once' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS Software Update Point'; SiteCode = 'CON' }
            [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS Software Update Point'; SiteCode = 'CON' }
            [pscustomobject]@{ ServerName = 'CM02.contoso.com'; RoleName = 'SMS Software Update Point'; SiteCode = 'CON' }
        }
        $r = Test-SctSoftwareUpdatePoint -SiteCode CON
        $r.Data.Count | Should -Be 2
        $r.Summary | Should -Match 'scan source'
    }
    It 'reports when there is none' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctSoftwareUpdatePoint -SiteCode CON).Summary | Should -Match 'no software update point'
    }
}

Describe 'Test-SctSiteBackupTask' {
    It 'passes when the backup task is enabled' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ItemName = 'Rebuild Indexes'; TaskName = 'Rebuild Indexes'; Enabled = $false; DeviceName = ''; DaysOfWeek = 1 }
            [pscustomobject]@{ ItemName = 'Backup SMS Site Server'; TaskName = 'Backup SMS Site Server'; Enabled = $true; DeviceName = ''; DaysOfWeek = 127 }
        }
        (Test-SctSiteBackupTask -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'warns when the backup task is off' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ItemName = 'Backup SMS Site Server'; TaskName = 'Backup SMS Site Server'; Enabled = $false; DeviceName = ''; DaysOfWeek = 127 }
        }
        (Test-SctSiteBackupTask -SiteCode CON).Status | Should -Be 'Warning'
    }
    It 'returns Investigate when the task is not found' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctSiteBackupTask -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Result rows' {
    It 'carry the priority and data source from the check table' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ClientsTotal = 10; ClientsActive = 10; ClientsInactive = 0 } }
        $r = Test-SctInactiveClient -SiteCode CON
        $r.Priority | Should -Be 'Medium'
        $r.DataSource | Should -Be 'Documented'
    }
    It 'every check in the table names a command the module exports' {
        foreach ($check in Get-SctCheck) {
            Get-Command -Module SccmToolkit -Name $check.Command -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
            $check.Priority | Should -BeIn @('High', 'Medium', 'Low')
        }
    }
}

Describe 'Test-SctClientPushAccount' {
    It 'passes when no account is configured' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ PropertyListName = 'Reserved2'; Values = @() } }
        (Test-SctClientPushAccount -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'warns and lists each account once' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PropertyListName = 'Reserved2'; Values = @('CONTOSO\svc-push', 'CONTOSO\svc-push2') }
            [pscustomobject]@{ PropertyListName = 'Reserved2'; Values = @('CONTOSO\svc-push') }
        }
        $r = Test-SctClientPushAccount -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.Count | Should -Be 2
        $r.DataSource | Should -Be 'Undocumented'
    }
}

Describe 'Test-SctNetworkAccessAccount' {
    It 'passes when the list is empty' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ClientComponentName = 'Software Distribution'; PropLists = @([pscustomobject]@{ PropertyListName = 'Network Access User Names'; Values = @() }) }
        }
        (Test-SctNetworkAccessAccount -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'warns when an account is configured' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ClientComponentName = 'Software Distribution'; PropLists = @(
                    [pscustomobject]@{ PropertyListName = 'Other'; Values = @('x') }
                    [pscustomobject]@{ PropertyListName = 'Network Access User Names'; Values = @('CONTOSO\svc-naa') }) }
        }
        $r = Test-SctNetworkAccessAccount -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.Count | Should -Be 1
    }
    It 'returns Investigate when the component is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctNetworkAccessAccount -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctDiscoveryMethod' {
    It 'lists enabled and disabled methods' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_AD_SYSTEM_DISCOVERY_AGENT'; Props = @([pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'ACTIVE' }) }
            [pscustomobject]@{ ComponentName = 'SMS_AD_USER_DISCOVERY_AGENT'; Props = @([pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'INACTIVE' }) }
            [pscustomobject]@{ ComponentName = 'SMS_SOMETHING_ELSE_DISCOVERY'; Props = @() }
        }
        $r = Test-SctDiscoveryMethod -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 2
        $r.Summary | Should -Match 'Active Directory System Discovery'
        $r.Summary | Should -Not -Match 'User Discovery'
    }
    It 'says so when nothing is enabled' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_NETWORK_DISCOVERY'; Props = @([pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'INACTIVE' }) }
        }
        (Test-SctDiscoveryMethod -SiteCode CON).Summary | Should -Match 'No discovery method is enabled'
    }
    It 'returns Investigate when no discovery component is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctDiscoveryMethod -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctCoMgmtWorkload' {
    BeforeAll {
        # Made-up policy layout. The real layout is undocumented and still has to be confirmed on a live site.
        $script:policyTemplate = '<DesiredConfigurationDigest xmlns="http://schemas.microsoft.com/SystemsCenterConfigurationManager/2009/07/10/DesiredConfiguration"><ConfigurationPolicy><Rules>' +
        '<Rule><Annotation><DisplayName ResourceId="AutoEnroll_Name"/></Annotation><Expression><Operands><ConstantValue Value="True"/></Operands></Expression></Rule>' +
        '<Rule><Annotation><DisplayName ResourceId="Other_Name"/></Annotation><Expression><Operands><ConstantValue Value="1"/></Operands></Expression></Rule>' +
        '<Rule><Annotation><DisplayName ResourceId="{0}"/></Annotation><Expression><Operands><ConstantValue Value="{1}"/></Operands></Expression></Rule>' +
        '</Rules></ConfigurationPolicy></DesiredConfigurationDigest>'
        # The mock runs inside the module, so the test hands it the XML through a global variable.
        Mock -ModuleName SccmToolkit Get-SctPolicyXml { $global:SctTestPolicyXml }
    }
    AfterAll {
        Remove-Variable -Name SctTestPolicyXml -Scope Global -ErrorAction SilentlyContinue
    }
    It 'reports no policy' {
        $global:SctTestPolicyXml = $null
        (Test-SctCoMgmtWorkload -SiteCode CON).Summary | Should -Match 'No production co-management policy'
    }
    It 'decodes the workloads from a rule named for workloads' {
        $global:SctTestPolicyXml = $script:policyTemplate -f 'Workloads_Name', '8275'
        $r = Test-SctCoMgmtWorkload -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.WorkloadValue | Should -Be 8275
        $r.Data.OnIntune | Should -Be @('Compliance policies', 'Windows Update policies', 'Client apps')
    }
    It 'falls back to the third rule when no rule is named for workloads' {
        $global:SctTestPolicyXml = $script:policyTemplate -f 'Something_Name', '255'
        $r = Test-SctCoMgmtWorkload -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.OnIntune.Count | Should -Be 7
    }
    It 'returns Investigate and the rules it found when the value is not a number' {
        $global:SctTestPolicyXml = $script:policyTemplate -f 'Workloads_Name', 'abc'
        $r = Test-SctCoMgmtWorkload -SiteCode CON
        $r.Status | Should -Be 'Investigate'
        $r.Data.Rules.Count | Should -Be 3
    }
}

Describe 'Co-management state checks' {
    BeforeEach {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ResourceID = 1; ComgmtPolicyPresent = $true; MDMEnrolled = $true; HybridAADJoined = $true; AADJoined = $true }
            [pscustomobject]@{ ResourceID = 2; ComgmtPolicyPresent = $true; MDMEnrolled = $false; HybridAADJoined = $true; AADJoined = $true }
            [pscustomobject]@{ ResourceID = 3; ComgmtPolicyPresent = $false; MDMEnrolled = $true; HybridAADJoined = $false; AADJoined = $true }
            [pscustomobject]@{ ResourceID = 4; ComgmtPolicyPresent = $false; MDMEnrolled = $false; HybridAADJoined = $false; AADJoined = $false }
        }
    }
    It 'counts clients enrolled in Intune' {
        $r = Test-SctCoManagedDevice -SiteCode CON
        $r.Data.Reporting | Should -Be 4
        $r.Data.Enrolled | Should -Be 2
        $r.Data.NotEnrolled | Should -Be 2
        $r.Summary | Should -Match 'unmanaged'
    }
    It 'counts join states' {
        $r = Test-SctDeviceJoinState -SiteCode CON
        $r.Data.HybridJoined | Should -Be 2
        $r.Data.EntraJoined | Should -Be 1
        $r.Data.Neither | Should -Be 1
    }
}

Describe 'Test-SctCloudManagementGateway' {
    It 'counts connection point servers' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS Cloud Proxy Connector'; SiteCode = 'CON' } }
        (Test-SctCloudManagementGateway -SiteCode CON).Data.ConnectionPoints | Should -Be 1
    }
    It 'reports when there is none' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctCloudManagementGateway -SiteCode CON).Summary | Should -Match 'no cloud management gateway'
    }
}

Describe 'Test-SctPxePassword' {
    It 'passes when no distribution point has PXE enabled' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ RoleName = 'SMS Distribution Point'; Props = @([pscustomobject]@{ PropertyName = 'IsPXE'; Value = 0; Value1 = '' }) }
        }
        (Test-SctPxePassword -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'warns when a PXE distribution point has no password' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ RoleName = 'SMS Distribution Point'; Props = @(
                    [pscustomobject]@{ PropertyName = 'IsPXE'; Value = 1; Value1 = '' }
                    [pscustomobject]@{ PropertyName = 'PXEPassword'; Value = 0; Value1 = '' }
                    [pscustomobject]@{ PropertyName = 'SupportUnknownMachines'; Value = 1; Value1 = '' }) }
            [pscustomobject]@{ RoleName = 'SMS Distribution Point'; Props = @(
                    [pscustomobject]@{ PropertyName = 'IsPXE'; Value = 1; Value1 = '' }
                    [pscustomobject]@{ PropertyName = 'PXEPassword'; Value = 0; Value1 = 'made-up-encrypted-value' }) }
        }
        $r = Test-SctPxePassword -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.PxeEnabled | Should -Be 2
        $r.Data.WithoutPassword | Should -Be 1
        $r.Data.UnknownComputerSupport | Should -Be 1
    }
}

Describe 'Test-SctBootImageCommandSupport' {
    It 'warns when a boot image has command support enabled' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PackageID = 'CON00005'; EnableLabShell = $true }
            [pscustomobject]@{ PackageID = 'CON00006'; EnableLabShell = $false }
        }
        $r = Test-SctBootImageCommandSupport -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.CommandSupportEnabled | Should -Be 1
    }
    It 'passes when none has it' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ PackageID = 'CON00005'; EnableLabShell = $false } }
        (Test-SctBootImageCommandSupport -SiteCode CON).Status | Should -Be 'Pass'
    }
}

Describe 'Test-SctAdministrator' {
    It 'counts Full Administrators when roles are returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ LogonName = 'CONTOSO\admin1'; IsGroup = $false; RoleNames = @('Full Administrator') }
            [pscustomobject]@{ LogonName = 'CONTOSO\CM Admins'; IsGroup = $true; RoleNames = @('Full Administrator') }
            [pscustomobject]@{ LogonName = 'CONTOSO\reader'; IsGroup = $false; RoleNames = @('Read-only Analyst') }
        }
        $r = Test-SctAdministrator -SiteCode CON -MaxFullAdministrators 1
        $r.Status | Should -Be 'Warning'
        $r.Data.FullAdministrators | Should -Be 2
        $r.Data.Groups | Should -Be 1
    }
    It 'says so when roles are not returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ LogonName = 'CONTOSO\admin1'; IsGroup = $false; RoleNames = $null } }
        $r = Test-SctAdministrator -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.RolesReturned | Should -BeFalse
    }
}

Describe 'Test-SctForest' {
    It 'counts distinct forests' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ForestFQDN = 'contoso.com' }
            [pscustomobject]@{ ForestFQDN = 'fabrikam.com' }
            [pscustomobject]@{ ForestFQDN = 'contoso.com' }
        }
        $r = Test-SctForest -SiteCode CON
        $r.Data.Count | Should -Be 2
        $r.Summary | Should -Match 'several forests'
    }
}

Describe 'Test-SctComponentStatus' {
    It 'fails when a component is critical and names it' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_WSUS_SYNC_MANAGER'; MachineName = 'CM01'; Status = 2 }
            [pscustomobject]@{ ComponentName = 'SMS_MP_CONTROL_MANAGER'; MachineName = 'CM01'; Status = 1 }
            [pscustomobject]@{ ComponentName = 'SMS_EXECUTIVE'; MachineName = 'CM01'; Status = 0 }
        }
        $r = Test-SctComponentStatus -SiteCode CON
        $r.Status | Should -Be 'Fail'
        $r.Data.Critical | Should -Be 1
        $r.Data.Names | Should -Be @('SMS_WSUS_SYNC_MANAGER')
    }
    It 'passes when every component is OK' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ComponentName = 'SMS_EXECUTIVE'; MachineName = 'CM01'; Status = 0 } }
        (Test-SctComponentStatus -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'returns Investigate when nothing is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctComponentStatus -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctSiteSystemStatus' {
    It 'warns when a role is in warning' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ Role = 'Management point'; SiteSystem = 'x'; Status = 1 }
            [pscustomobject]@{ Role = 'Distribution point'; SiteSystem = 'x'; Status = 0 }
        }
        (Test-SctSiteSystemStatus -SiteCode CON).Status | Should -Be 'Warning'
    }
}

Describe 'Test-SctUpdateSync' {
    It 'fails on a failed synchronization' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ WSUSServerName = 'CM01'; LastSyncState = 6703; LastSyncErrorCode = 5 } }
        (Test-SctUpdateSync -SiteCode CON).Status | Should -Be 'Fail'
    }
    It 'passes on success' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ WSUSServerName = 'CM01'; LastSyncState = 6702; LastSyncErrorCode = 0 } }
        (Test-SctUpdateSync -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'reports Info when the site has no status' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctUpdateSync -SiteCode CON).Status | Should -Be 'Info'
    }
}

Describe 'Test-SctBoundaryWithoutGroup' {
    It 'warns about boundaries in no group' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ BoundaryID = 1; GroupCount = 0 }
            [pscustomobject]@{ BoundaryID = 2; GroupCount = 2 }
        }
        $r = Test-SctBoundaryWithoutGroup -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.WithoutGroup | Should -Be 1
    }
}

Describe 'Saving, reporting and comparing results' {
    BeforeAll {
        function New-TestRow {
            param($Id, $Status, $Summary = 'Summary text', $Priority = 'High', $DataSource = 'Documented')
            [pscustomobject]@{
                Id = $Id; Name = "Check $Id"; Area = 'Site'; Priority = $Priority; Status = $Status; Summary = $Summary
                SiteCode = 'CON'; Source = 'https://learn.microsoft.com/intune/configmgr/'; DataSource = $DataSource
                Data = [pscustomobject]@{ Count = 2; Servers = @('CM01.contoso.com', 'CM02.contoso.com') }; CheckedAt = (Get-Date)
            }
        }
    }
    It 'saves results and reads them back' {
        $file = Join-Path $TestDrive 'run.json'
        @((New-TestRow 'SCT.A.001' 'Pass'), (New-TestRow 'SCT.A.002' 'Warning')) | Export-SctResult -Path $file | Out-Null
        $back = @(Import-SctResult -Path $file)
        $back.Count | Should -Be 2
        $back[1].Status | Should -Be 'Warning'
        @($back[0].Data.Servers).Count | Should -Be 2
    }
    It 'compares two runs' {
        $first = @((New-TestRow 'SCT.A.001' 'Warning'), (New-TestRow 'SCT.A.002' 'Pass'), (New-TestRow 'SCT.A.003' 'Info'))
        $second = @((New-TestRow 'SCT.A.001' 'Pass'), (New-TestRow 'SCT.A.002' 'Pass'), (New-TestRow 'SCT.A.004' 'Fail'))
        $diff = @(Compare-SctResult -Reference $first -Difference $second)
        ($diff | Where-Object Id -eq 'SCT.A.001').Change | Should -Be 'Changed'
        ($diff | Where-Object Id -eq 'SCT.A.001').StatusBefore | Should -Be 'Warning'
        ($diff | Where-Object Id -eq 'SCT.A.002').Change | Should -Be 'Unchanged'
        ($diff | Where-Object Id -eq 'SCT.A.003').Change | Should -Be 'Removed'
        ($diff | Where-Object Id -eq 'SCT.A.004').Change | Should -Be 'Added'
    }
    It 'writes an HTML page with findings first and text encoded' {
        $file = Join-Path $TestDrive 'report.html'
        @((New-TestRow 'SCT.A.001' 'Pass'), (New-TestRow 'SCT.A.002' 'Fail' 'Value <b>5</b> & more' 'High' 'Undocumented')) |
            Export-SctHtmlReport -Path $file -Title 'Contoso assessment' | Out-Null
        $html = [System.IO.File]::ReadAllText($file)
        $html | Should -Match 'Contoso assessment'
        $html | Should -Match '&lt;b&gt;5&lt;/b&gt; &amp; more'
        $html | Should -Not -Match '<b>5</b>'
        $html | Should -Match 'unconfirmed data source'
        $html.IndexOf('SCT.A.002') | Should -BeLessThan $html.IndexOf('SCT.A.001')
    }
}

Describe 'Verified marker' {
    It 'is on every row of the check list and is false until a check is confirmed on a live site' {
        $checks = @(Get-SctCheck)
        $checks.Count | Should -BeGreaterThan 20
        @($checks | Where-Object { $null -eq $_.Verified }).Count | Should -Be 0
        # Five so far, all compared with the console on a 2603 lab site. Change this with the table.
        @($checks | Where-Object { $_.Verified } | ForEach-Object { $_.Id } | Sort-Object) | Should -Be @('SCT.CLIENT.001', 'SCT.CLIENT.003', 'SCT.CLIENT.004', 'SCT.CLOUD.004', 'SCT.OPS.001')
        ($checks | Where-Object { $_.Id -eq 'SCT.OPS.001' }).VerifiedOn | Should -Be '2603'
    }
    It 'is carried on a result row' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ BoundaryID = 1; GroupCount = 1 } }
        $r = Test-SctBoundaryWithoutGroup -SiteCode CON
        $r.Verified | Should -Be $false
        $r.PSObject.Properties.Name | Should -Contain 'VerifiedOn'
    }
    It 'is shown in the HTML report' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ BoundaryID = 1; GroupCount = 1 } }
        $path = Join-Path $TestDrive 'verified.html'
        Test-SctBoundaryWithoutGroup -SiteCode CON | Export-SctHtmlReport -Path $path | Out-Null
        $html = Get-Content -LiteralPath $path -Raw
        $html | Should -Match '1 of 1 checks have not yet been verified against a live site'
        $html | Should -Match '<th>Verified</th>'
    }
}

Describe 'Invoke-SccmAssessment.ps1 (the one-command run script)' {
    It 'runs every check and writes the four result files into a time-stamped folder' {
        # Made-up site: only the site row answers; every other read returns nothing.
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'FROM SMS_Site ') { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.9141.1000'; BuildNumber = 9141; Type = 2 } }
        }
        Mock -ModuleName SccmToolkit Get-SctPolicyXml { }
        $script = Join-Path $PSScriptRoot '..\Invoke-SccmAssessment.ps1'
        $out = Join-Path $TestDrive 'Output'
        $rows = @(& $script -SiteCode CON -OutputRoot $out -Quiet -PassThru 6>$null 3>$null)
        $rows.Count | Should -Be @(Get-SctCheck).Count
        $run = @(Get-ChildItem -LiteralPath $out -Directory)
        $run.Count | Should -Be 1
        $run[0].Name | Should -Match '^\d{8}-\d{6}$'
        foreach ($name in 'results.json', 'results.csv', 'assessment.html', 'summary.md') {
            Join-Path $run[0].FullName $name | Should -Exist
        }
        @(Import-SctResult (Join-Path $run[0].FullName 'results.json')).Count | Should -Be $rows.Count
        @(Import-Csv (Join-Path $run[0].FullName 'results.csv')).Count | Should -Be $rows.Count
        (Get-Content (Join-Path $run[0].FullName 'summary.md') -Raw) | Should -Match 'site code: CON'
        # The site documentation is written on every run unless -NoDocumentation is given.
        Join-Path $run[0].FullName 'documentation\index.html' | Should -Exist
        Join-Path $run[0].FullName 'documentation\data\collections.csv' | Should -Exist
        (Get-Content (Join-Path $run[0].FullName 'summary.md') -Raw) | Should -Match 'documentation\\index\.html'
    }
    It 'leaves the site documentation out with -NoDocumentation' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'FROM SMS_Site ') { [pscustomobject]@{ SiteCode = 'CON'; Version = '5.00.9141.1000'; BuildNumber = 9141; Type = 2 } }
        }
        Mock -ModuleName SccmToolkit Get-SctPolicyXml { }
        $out = Join-Path $TestDrive 'OutputNoDoc'
        & (Join-Path $PSScriptRoot '..\Invoke-SccmAssessment.ps1') -SiteCode CON -OutputRoot $out -Quiet -NoDocumentation 6>$null 3>$null | Out-Null
        $run = @(Get-ChildItem -LiteralPath $out -Directory)
        Join-Path $run[0].FullName 'documentation' | Should -Not -Exist
    }
}

Describe 'Runs saved by an older version' {
    It 'can still be reported on although their rows have no Verified property' {
        $old = [pscustomobject]@{ Id = 'SCT.SITE.001'; Name = 'Site version is in support'; Area = 'Site'; Priority = 'Medium'; Status = 'Pass'
            Summary = 'Version 2509 is supported.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Data = $null; CheckedAt = (Get-Date) }
        $html = Join-Path $TestDrive 'old.html'; $json = Join-Path $TestDrive 'old.json'
        { $old | Export-SctHtmlReport -Path $html | Out-Null } | Should -Not -Throw
        { $old | Export-SctResult -Path $json | Out-Null } | Should -Not -Throw
        (Import-SctResult $json)[0].Verified | Should -Be $false
    }
}

Describe 'Test-SctBoundaryGroup' {
    It 'warns when a boundary group has no site systems or no boundaries' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ GroupID = 1; MemberCount = 3; SiteSystemCount = 2 }
            [pscustomobject]@{ GroupID = 2; MemberCount = 0; SiteSystemCount = 1 }
            [pscustomobject]@{ GroupID = 3; MemberCount = 4; SiteSystemCount = 0 }
        }
        $r = Test-SctBoundaryGroup -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.WithoutBoundaries | Should -Be 1
        $r.Data.WithoutSiteSystems | Should -Be 1
    }
    It 'passes when every group has both' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ GroupID = 1; MemberCount = 3; SiteSystemCount = 2 } }
        (Test-SctBoundaryGroup -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'returns Info when there are no boundary groups' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctBoundaryGroup -SiteCode CON).Status | Should -Be 'Info'
    }
}

Describe 'Test-SctIncrementalCollection' {
    It 'counts refresh types 4 and 6 as incremental and passes under the limit' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'CON00001'; RefreshType = 1 }
            [pscustomobject]@{ CollectionID = 'CON00002'; RefreshType = 2 }
            [pscustomobject]@{ CollectionID = 'CON00003'; RefreshType = 4 }
            [pscustomobject]@{ CollectionID = 'CON00004'; RefreshType = 6 }
        }
        $r = Test-SctIncrementalCollection -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.Incremental | Should -Be 2
    }
    It 'fails above the fail limit' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'CON00003'; RefreshType = 4 }
            [pscustomobject]@{ CollectionID = 'CON00004'; RefreshType = 6 }
        }
        (Test-SctIncrementalCollection -SiteCode CON -MaxIncremental 0 -FailIncremental 1).Status | Should -Be 'Fail'
    }
    It 'uses 125 and 200 as its default limits' {
        $command = Get-Command Test-SctIncrementalCollection
        $command.ScriptBlock.Ast.Body.ParamBlock.Parameters.Where({ $_.Name.VariablePath.UserPath -eq 'MaxIncremental' }).DefaultValue.Value | Should -Be 125
        $command.ScriptBlock.Ast.Body.ParamBlock.Parameters.Where({ $_.Name.VariablePath.UserPath -eq 'FailIncremental' }).DefaultValue.Value | Should -Be 200
    }
    It 'warns above the limit' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'CON00003'; RefreshType = 4 }
            [pscustomobject]@{ CollectionID = 'CON00004'; RefreshType = 6 }
        }
        (Test-SctIncrementalCollection -SiteCode CON -MaxIncremental 1).Status | Should -Be 'Warning'
    }
    It 'returns Info when the refresh type is not returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'CON00001'; RefreshType = $null }
            [pscustomobject]@{ CollectionID = 'CON00002'; RefreshType = $null }
        }
        $r = Test-SctIncrementalCollection -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.RefreshTypeReturned | Should -Be $false
    }
}

Describe 'Test-SctCollectionVariable' {
    It 'warns and adds up the variables' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'CON00010'; CollectionVariablesCount = 2 }
            [pscustomobject]@{ CollectionID = 'CON00011'; CollectionVariablesCount = 1 }
        }
        $r = Test-SctCollectionVariable -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.CollectionsWithVariables | Should -Be 2
        $r.Data.Variables | Should -Be 3
    }
    It 'passes when no collection has variables' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctCollectionVariable -SiteCode CON).Status | Should -Be 'Pass'
    }
}

Describe 'Test-SctAutoDeploymentRule' {
    It 'warns when an enabled rule failed on its last run' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ AutoDeploymentID = 1; AutoDeploymentEnabled = $true; LastErrorCode = 0; IsServicingPlan = $false }
            [pscustomobject]@{ AutoDeploymentID = 2; AutoDeploymentEnabled = $true; LastErrorCode = -2016409844; IsServicingPlan = $false }
        }
        $r = Test-SctAutoDeploymentRule -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.EnabledFailing | Should -Be 1
    }
    It 'ignores a failed rule that is disabled' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ AutoDeploymentID = 1; AutoDeploymentEnabled = $true; LastErrorCode = 0; IsServicingPlan = $true }
            [pscustomobject]@{ AutoDeploymentID = 2; AutoDeploymentEnabled = $false; LastErrorCode = 5; IsServicingPlan = $false }
        }
        $r = Test-SctAutoDeploymentRule -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Enabled | Should -Be 1
        $r.Data.ServicingPlans | Should -Be 1
    }
    It 'returns Info when there are no rules' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctAutoDeploymentRule -SiteCode CON).Status | Should -Be 'Info'
    }
}

Describe 'Test-SctPackage' {
    It 'counts classic packages' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PackageID = 'CON00020'; Name = 'Contoso VPN'; IsPredefinedPackage = $false }
            [pscustomobject]@{ PackageID = 'CON00021'; Name = 'Contoso Fonts'; IsPredefinedPackage = $false }
        }
        $r = Test-SctPackage -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Packages | Should -Be 2
        $r.Data.BuiltIn | Should -Be 0
    }
    It 'does not count the packages Configuration Manager created for itself' {
        # The three packages a fresh site has (first live run).
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ PackageID = 'CON00001'; Name = 'User State Migration Tool for Windows'; IsPredefinedPackage = $false }
            [pscustomobject]@{ PackageID = 'CON00004'; Name = 'Configuration Manager Client Package'; IsPredefinedPackage = $true }
            [pscustomobject]@{ PackageID = 'CON00007'; Name = 'Configuration Manager Client Piloting Package'; IsPredefinedPackage = $false }
            [pscustomobject]@{ PackageID = 'CON00020'; Name = 'Contoso VPN'; IsPredefinedPackage = $false }
        }
        $r = Test-SctPackage -SiteCode CON
        $r.Data.Packages | Should -Be 1
        $r.Data.BuiltIn | Should -Be 3
        $r.Summary | Should -Match 'not counting 3'
    }
    It 'reports zero without the replacement sentence' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctPackage -SiteCode CON
        $r.Data.Packages | Should -Be 0
        $r.Summary | Should -Be '0 classic packages.'
    }
}

Describe 'Test-SctDeployment' {
    It 'counts deployments by type and puts unknown types under other' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ DeploymentID = 'a'; FeatureType = 1 }
            [pscustomobject]@{ DeploymentID = 'b'; FeatureType = 1 }
            [pscustomobject]@{ DeploymentID = 'c'; FeatureType = 5 }
            [pscustomobject]@{ DeploymentID = 'd'; FeatureType = 7 }
            [pscustomobject]@{ DeploymentID = 'e'; FeatureType = 11 }
        }
        $r = Test-SctDeployment -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Total | Should -Be 5
        $r.Data.Applications | Should -Be 2
        $r.Data.SoftwareUpdates | Should -Be 1
        $r.Data.TaskSequences | Should -Be 1
        $r.Data.Programs | Should -Be 0
        $r.Data.Other | Should -Be 1
    }
}

Describe 'Test-SctContentDistribution' {
    It 'warns when a distribution point group reports errors' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ GroupID = 'g1'; NumberErrors = 0; NumberInProgress = 1; NumberSuccess = 40 }
            [pscustomobject]@{ GroupID = 'g2'; NumberErrors = 3; NumberInProgress = 0; NumberSuccess = 12 }
        }
        $r = Test-SctContentDistribution -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.GroupsWithErrors | Should -Be 1
        $r.Data.Errors | Should -Be 3
        $r.Data.InProgress | Should -Be 1
    }
    It 'passes when no group reports errors' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ GroupID = 'g1'; NumberErrors = 0; NumberInProgress = 0; NumberSuccess = 40 } }
        (Test-SctContentDistribution -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'returns Info when there are no distribution point groups' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctContentDistribution -SiteCode CON).Status | Should -Be 'Info'
    }
}

Describe 'Skipping checks the account has no access for' {
    It 'warns once, carries on, and returns an Investigate row with the reason for each check it could not run' {
        # The SMS Provider answers (with nothing); Windows on the server refuses.
        Mock -ModuleName SccmToolkit Get-SctCimData { if ($Namespace -eq 'root\cimv2') { throw 'Access is denied.' } }
        Mock -ModuleName SccmToolkit Get-SctPolicyXml { }
        $all = @(Invoke-SctAssessment -SiteCode CON 3>&1)
        $warnings = @($all | Where-Object { $_ -is [System.Management.Automation.WarningRecord] })
        $rows = @($all | Where-Object { $_ -isnot [System.Management.Automation.WarningRecord] })
        $warnings.Count | Should -Be 1
        "$($warnings[0])" | Should -Match 'SCT\.SRV\.001'
        "$($warnings[0])" | Should -Match 'The other checks continue'
        $rows.Count | Should -Be @(Get-SctCheck).Count
        $skipped = @($rows | Where-Object { $_.Status -eq 'Investigate' -and $_.Summary -like 'Could not run:*' })
        @($rows | Where-Object { $_.Status -eq 'Skipped' }).Count | Should -Be 0
        $skipped.Count | Should -Be 2
        $skipped[0].Name | Should -Be 'Site server disks have free space'
        $skipped[0].Summary | Should -Match 'Access is denied'
    }
    It 'does not warn when the access is there' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        Mock -ModuleName SccmToolkit Get-SctPolicyXml { }
        $all = @(Invoke-SctAssessment -SiteCode CON 3>&1)
        @($all | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }).Count | Should -Be 0
    }
    It 'lists what each check requires' {
        (Get-SctCheck | Where-Object { $_.Id -eq 'SCT.SRV.001' }).Requires | Should -Be 'ServerWmi'
        (Get-SctCheck | Where-Object { $_.Id -eq 'SCT.SITE.001' }).Requires | Should -Be 'Provider'
    }
    It 'shows checks that could not run in the HTML report' {
        Mock -ModuleName SccmToolkit Get-SctCimData { throw 'Access is denied.' }
        $path = Join-Path $TestDrive 'skipped.html'
        Test-SctSiteServerDisk -SiteCode CON | Export-SctHtmlReport -Path $path | Out-Null
        (Get-Content -LiteralPath $path -Raw) | Should -Match '1 check\(s\) could not run'
    }
}

Describe 'Test-SctSiteServerDisk' {
    BeforeEach {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ DeviceID = 'C:'; Size = 100GB; FreeSpace = 40GB }
            [pscustomobject]@{ DeviceID = 'E:'; Size = 200GB; FreeSpace = 8GB }
            [pscustomobject]@{ DeviceID = 'Z:'; Size = 0; FreeSpace = 0 }
        }
    }
    It 'fails when a disk is below the fail limit and ignores a disk with no size' {
        $r = Test-SctSiteServerDisk -SiteCode CON
        $r.Status | Should -Be 'Fail'
        @($r.Data).Count | Should -Be 2
        ($r.Data | Where-Object { $_.Drive -eq 'E:' }).FreePercent | Should -Be 4
    }
    It 'uses 20 and 10 percent as its default limits' {
        # C: has 40% free and E: 4%. With only E: at 15% the default must warn (below 20) and not fail (not below 10).
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ DeviceID = 'E:'; Size = 200GB; FreeSpace = 30GB } }
        (Test-SctSiteServerDisk -SiteCode CON).Status | Should -Be 'Warning'
    }
    It 'warns between the two limits' {
        (Test-SctSiteServerDisk -SiteCode CON -FailPercent 2).Status | Should -Be 'Warning'
    }
    It 'passes above the warning limit' {
        (Test-SctSiteServerDisk -SiteCode CON -FailPercent 2 -WarnPercent 3).Status | Should -Be 'Pass'
    }
    It 'is skipped, with the reason, when Windows on the server cannot be read' {
        Mock -ModuleName SccmToolkit Get-SctCimData { throw 'Access is denied.' }
        $r = Test-SctSiteServerDisk -SiteCode CON
        $r.Status | Should -Be 'Investigate'
        $r.Summary | Should -Match 'Could not run'
        $r.Summary | Should -Match 'Access is denied'
    }
}

Describe 'Test-SctSiteServerAdministrator' {
    It 'lists the members of the built-in Administrators group' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'FROM Win32_Group ') { return [pscustomobject]@{ Domain = 'CM01'; Name = 'Administrators' } }
            [pscustomobject]@{ PartComponent = [pscustomobject]@{ Domain = 'CONTOSO'; Name = 'CM Admins' } }
            [pscustomobject]@{ PartComponent = [pscustomobject]@{ Domain = 'CM01'; Name = 'Administrator' } }
        }
        $r = Test-SctSiteServerAdministrator -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 2
        $r.Data.Members | Should -Contain 'CONTOSO\CM Admins'
    }
    It 'is skipped when Windows on the server cannot be read' {
        Mock -ModuleName SccmToolkit Get-SctCimData { throw 'Access is denied.' }
        (Test-SctSiteServerAdministrator -SiteCode CON).Status | Should -Be 'Investigate'
    }
    It 'returns Investigate when the group is not returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctSiteServerAdministrator -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'A check that breaks during a run' {
    It 'is reported under its real name and area, not its function name' {
        # Only the boot image read fails, as on the first live run.
        Mock -ModuleName SccmToolkit Get-SctCimData { if ($Query -match 'SMS_BootImagePackage') { throw 'Generic failure' } }
        Mock -ModuleName SccmToolkit Get-SctPolicyXml { }
        $row = @(Invoke-SctAssessment -SiteCode CON 3>$null) | Where-Object { $_.Id -eq 'SCT.SEC.002' }
        $row.Status | Should -Be 'Investigate'
        $row.Name | Should -Be 'Boot images have command support off'
        $row.Area | Should -Be 'Security'
        $row.Summary | Should -Match 'Generic failure'
    }
}

# ---- Checks added in 0.12.0. The rows below copy the shapes a live 2603 site returned; names are Contoso. ----
Describe 'Test-SctDiscoveryMethod with Heartbeat and Network Discovery' {
    It 'reads Network Discovery from its own property and Heartbeat Discovery from the client configuration' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_SCI_ClientConfig') {
                return [pscustomobject]@{ ItemName = 'Client Properties'; Props = @([pscustomobject]@{ PropertyName = 'Enable Heartbeat DDR'; Value = 1; Value1 = 'REG_DWORD' }) }
            }
            [pscustomobject]@{ ComponentName = 'SMS_AD_SYSTEM_DISCOVERY_AGENT'; Props = @([pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'INACTIVE' }) }
            [pscustomobject]@{ ComponentName = 'SMS_NETWORK_DISCOVERY'; Props = @([pscustomobject]@{ PropertyName = 'Discovery Enabled'; Value = 0; Value1 = 'TRUE' }) }
        }
        $r = Test-SctDiscoveryMethod -SiteCode CON
        $r.Status | Should -Be 'Info'
        ($r.Data | Where-Object Method -eq 'Network Discovery').Enabled | Should -Be $true
        ($r.Data | Where-Object Method -eq 'Heartbeat Discovery').Enabled | Should -Be $true
        ($r.Data | Where-Object Method -eq 'Active Directory System Discovery').Enabled | Should -Be $false
        $r.Summary | Should -Match 'Heartbeat Discovery'
    }
    It 'leaves Heartbeat Discovery out when the client configuration is not returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_SCI_ClientConfig') { return }
            [pscustomobject]@{ ComponentName = 'SMS_NETWORK_DISCOVERY'; Props = @([pscustomobject]@{ PropertyName = 'Discovery Enabled'; Value = 0; Value1 = 'FALSE' }) }
        }
        $r = Test-SctDiscoveryMethod -SiteCode CON
        @($r.Data | Where-Object Method -eq 'Heartbeat Discovery').Count | Should -Be 0
        $r.Summary | Should -Match 'No discovery method is enabled'
    }
    It 'warns when Heartbeat Discovery is off' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_SCI_ClientConfig') {
                return [pscustomobject]@{ ItemName = 'Client Properties'; Props = @([pscustomobject]@{ PropertyName = 'Enable Heartbeat DDR'; Value = 0; Value1 = 'REG_DWORD' }) }
            }
            [pscustomobject]@{ ComponentName = 'SMS_AD_SYSTEM_DISCOVERY_AGENT'; Props = @([pscustomobject]@{ PropertyName = 'SETTINGS'; Value = 0; Value1 = 'ACTIVE' }) }
        }
        $r = Test-SctDiscoveryMethod -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Summary | Should -Match 'Heartbeat Discovery is off'
    }
}

Describe 'Test-SctClientCommunication' {
    BeforeAll {
        function New-CommRows([int] $State, [int] $MpSsl) {
            @{
                Component = [pscustomobject]@{ ComponentName = 'SMS_SITE_COMPONENT_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'IISSSLState'; Value = $State }) }
                Roles     = @(
                    [pscustomobject]@{ RoleName = 'SMS Management Point'; NetworkOSPath = '\\CM01.contoso.com'; Props = @([pscustomobject]@{ PropertyName = 'SslState'; Value = $MpSsl }) }
                    [pscustomobject]@{ RoleName = 'SMS Distribution Point'; NetworkOSPath = '\\CM01.contoso.com'; Props = @([pscustomobject]@{ PropertyName = 'SslState'; Value = 0 }) }
                )
            }
        }
    }
    AfterAll { Remove-Variable -Name SctTestRows -Scope Global -ErrorAction SilentlyContinue }
    # A mock body cannot see the test's own variables, so the rows go through a global one.
    It 'reads 1248 as Enhanced HTTP with the revocation list check on' {
        $global:SctTestRows = New-CommRows 1248 0
        Mock -ModuleName SccmToolkit Get-SctCimData { if ($Query -match 'SysResUse') { $global:SctTestRows.Roles } else { $global:SctTestRows.Component } }
        $r = Test-SctClientCommunication -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.Mode | Should -Be 'Enhanced HTTP'
        $r.Data.ChecksCrl | Should -Be $true
        $r.Data.UsesPkiCert | Should -Be $false
        $r.Summary | Should -Match '0 of 2'
    }
    It 'reads 63 as HTTPS only and counts roles on HTTPS' {
        $global:SctTestRows = New-CommRows 63 1
        Mock -ModuleName SccmToolkit Get-SctCimData { if ($Query -match 'SysResUse') { $global:SctTestRows.Roles } else { $global:SctTestRows.Component } }
        $r = Test-SctClientCommunication -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.Mode | Should -Be 'HTTPS only'
        $r.Summary | Should -Match '1 of 2'
        $r.Data.Roles[0].Server | Should -Be 'CM01.contoso.com'
    }
    It 'reads 224 as HTTP without Enhanced HTTP and says it is deprecated' {
        $global:SctTestRows = New-CommRows 224 0
        Mock -ModuleName SccmToolkit Get-SctCimData { if ($Query -match 'SysResUse') { $global:SctTestRows.Roles } else { $global:SctTestRows.Component } }
        $r = Test-SctClientCommunication -SiteCode CON
        $r.Status | Should -Be 'Fail'
        $r.Data.Mode | Should -Be 'HTTP or HTTPS, without Enhanced HTTP'
        $r.Summary | Should -Match 'deprecated'
    }
    It 'returns Investigate when the setting is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctClientCommunication -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctUpdateBasedClientInstall' {
    It 'reports off for the value Disabled' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ComponentName = 'SMS_WSUS_CONFIGURATION_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'SMSClientDeployment'; Value = 0; Value1 = 'Disabled' }) } }
        $r = Test-SctUpdateBasedClientInstall -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.Enabled | Should -Be $false
    }
    It 'reports on for any other value' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ComponentName = 'SMS_WSUS_CONFIGURATION_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'SMSClientDeployment'; Value = 0; Value1 = 'Enabled' }) } }
        $r = Test-SctUpdateBasedClientInstall -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.Enabled | Should -Be $true
        $r.Summary | Should -Match 'Turn it off'
    }
    It 'returns Investigate when the component is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctUpdateBasedClientInstall -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctDiscoveryAccount' {
    It 'lists each account once across components' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_AD_SYSTEM_DISCOVERY_AGENT'; PropLists = @(
                    [pscustomobject]@{ PropertyListName = 'AD Containers'; Values = @('LDAP://DC=contoso,DC=com', '0', '0') }
                    [pscustomobject]@{ PropertyListName = 'AD Accounts:LDAP://DC=contoso,DC=com'; Values = @('CONTOSO\svc-discovery') }) }
            [pscustomobject]@{ ComponentName = 'SMS_AD_USER_DISCOVERY_AGENT'; PropLists = @(
                    [pscustomobject]@{ PropertyListName = 'AD Accounts:LDAP://DC=contoso,DC=com'; Values = @('CONTOSO\svc-discovery') }) }
            [pscustomobject]@{ ComponentName = 'SMS_NETWORK_DISCOVERY'; PropLists = @() }
        }
        $r = Test-SctDiscoveryAccount -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.Count | Should -Be 1
        $r.Data.Accounts | Should -Be 'CONTOSO\svc-discovery'
        @($r.Data.ByComponent).Count | Should -Be 2
    }
    It 'says so when no account is set' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ComponentName = 'SMS_AD_SYSTEM_DISCOVERY_AGENT'; PropLists = @() } }
        $r = Test-SctDiscoveryAccount -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.Count | Should -Be 0
        $r.Summary | Should -Match 'computer account'
    }
}

Describe 'Test-SctUpdatePointConnection' {
    It 'reports SSL off and the Windows Internal Database' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ RoleName = 'SMS Software Update Point'; NetworkOSPath = '\\CM01.contoso.com'; Props = @(
                    [pscustomobject]@{ PropertyName = 'SSLWSUS'; Value = 0 }
                    [pscustomobject]@{ PropertyName = 'WSUSIISPort'; Value = 8530 }
                    [pscustomobject]@{ PropertyName = 'WSUSIISSSLPort'; Value = 8531 }
                    [pscustomobject]@{ PropertyName = 'UseProxy'; Value = 0 }
                    [pscustomobject]@{ PropertyName = 'DBServerName'; Value = 0; Value2 = 'CM01.contoso.com\MICROSOFT##WID' }) }
        }
        $r = Test-SctUpdatePointConnection -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Data.WithSsl | Should -Be 0
        $r.Data.OnInternalDatabase | Should -Be 1
        $r.Data.Points[0].Port | Should -Be 8530
        $r.Summary | Should -Match '0 of 1'
    }
    It 'reports SSL on and SQL Server' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ RoleName = 'SMS Software Update Point'; NetworkOSPath = '\\WSUS01.contoso.com'; Props = @(
                    [pscustomobject]@{ PropertyName = 'SSLWSUS'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'DBServerName'; Value = 0; Value2 = 'SQL01.contoso.com' }) }
        }
        $r = Test-SctUpdatePointConnection -SiteCode CON
        $r.Status | Should -Be 'Pass'
        $r.Data.WithSsl | Should -Be 1
        $r.Data.Points[0].Database | Should -Be 'SQL Server'
    }
    It 'returns Info with a count of 0 when there is no software update point' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctUpdatePointConnection -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 0
    }
}

Describe 'Test-SctCloudClientSetting' {
    It 'reads the four switches' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ClientComponentName = 'Cloud'; Props = @(
                    [pscustomobject]@{ PropertyName = 'AllowCloudDP'; Value = 0 }
                    [pscustomobject]@{ PropertyName = 'AutoAADJoin'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'AllowCMG'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'AutoMDMEnrollment'; Value = 0 }) }
        }
        $r = Test-SctCloudClientSetting -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.RegisterWithEntra | Should -Be $true
        $r.Data.AllowCloudGateway | Should -Be $true
        $r.Data.AllowCloudContent | Should -Be $false
        $r.Summary | Should -Match 'Microsoft Entra ID is on'
    }
    It 'returns Investigate when the component is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctCloudClientSetting -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctMaintenanceTask' {
    It 'counts tasks and names the ones that are off' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ItemName = 'Delete Aged Discovery Data'; TaskName = 'Delete Aged Discovery Data'; Enabled = $true; DeleteOlderThan = 90; DaysOfWeek = 64 }
            [pscustomobject]@{ ItemName = 'Delete Inactive Client Discovery Data'; TaskName = 'Delete Inactive Client Discovery Data'; Enabled = $false; DeleteOlderThan = 90; DaysOfWeek = 64 }
            [pscustomobject]@{ ItemName = 'Backup SMS Site Server'; TaskName = ''; Enabled = $false; DeleteOlderThan = 0; DaysOfWeek = 127 }
        }
        $r = Test-SctMaintenanceTask -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 3
        $r.Data.On | Should -Be 1
        $r.Data.Off | Should -Contain 'Backup SMS Site Server'
        $r.Summary | Should -Match '1 of 3'
    }
    It 'returns Investigate when no task is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctMaintenanceTask -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

# ---- Inventory and replacement checks added in 0.12.0 (Ids from the agreed check list). ----
Describe 'Test-SctActiveDirectoryPublishing' {
    It 'reports the forests and the client install properties' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SiteDefinition') {
                return [pscustomobject]@{ SiteCode = 'CON'; PropLists = @([pscustomobject]@{ PropertyListName = 'Forest Publishing List'; Values = @('contoso.com') }) }
            }
            [pscustomobject]@{ ComponentName = 'SMS_CLIENT_CONFIG_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'Advanced Client Command Line'; Value = 0; Value1 = 'SMSSITECODE=CON' }) }
        }
        $r = Test-SctActiveDirectoryPublishing -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Published | Should -Be $true
        $r.Data.Forests | Should -Be 'contoso.com'
        $r.Data.ClientInstallProperties | Should -Be 'SMSSITECODE=CON'
    }
    It 'says so when the site does not publish' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SiteDefinition') { return [pscustomobject]@{ SiteCode = 'CON'; PropLists = @() } }
        }
        $r = Test-SctActiveDirectoryPublishing -SiteCode CON
        $r.Data.Published | Should -Be $false
        $r.Summary | Should -Match 'does not publish'
    }
    It 'returns Investigate when the site definition is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctActiveDirectoryPublishing -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctClientVersion' {
    It 'counts clients per version, most common first' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ResourceId = 1; ClientVersion = '5.00.9128.1007' }
            [pscustomobject]@{ ResourceId = 2; ClientVersion = '5.00.9146.1000' }
            [pscustomobject]@{ ResourceId = 3; ClientVersion = '5.00.9146.1000' }
        }
        $r = Test-SctClientVersion -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Clients | Should -Be 3
        $r.Data.VersionCount | Should -Be 2
        $r.Data.Versions[0].Version | Should -Be '5.00.9146.1000'
        $r.Data.Versions[0].Clients | Should -Be 2
    }
    It 'handles a site with no client' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctClientVersion -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Clients | Should -Be 0
    }
}

Describe 'Test-SctHierarchy' {
    It 'names the site types' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ SiteCode = 'CAS'; SiteName = 'Contoso central'; Type = 4; ReportingSiteCode = ''; Version = '5.00.9146.1000'; ServerName = 'CAS01.contoso.com' }
            [pscustomobject]@{ SiteCode = 'CON'; SiteName = 'Contoso'; Type = 2; ReportingSiteCode = 'CAS'; Version = '5.00.9146.1000'; ServerName = 'CM01.contoso.com' }
            [pscustomobject]@{ SiteCode = 'S01'; SiteName = 'Branch'; Type = 1; ReportingSiteCode = 'CON'; Version = '5.00.9146.1000'; ServerName = 'BR01.contoso.com' }
        }
        $r = Test-SctHierarchy -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 3
        ($r.Data.Sites | Where-Object SiteCode -eq 'S01').Type | Should -Be 'Secondary site'
        $r.Summary | Should -Match '1 central administration site'
    }
    It 'returns Investigate when no site is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctHierarchy -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctSiteSystemRole' {
    It 'groups roles by server without regard to case' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ServerName = 'CM01.CONTOSO.COM'; RoleName = 'SMS Component Server'; SiteCode = 'CON' }
            [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS Management Point'; SiteCode = 'CON' }
            [pscustomobject]@{ ServerName = 'DP01.contoso.com'; RoleName = 'SMS Distribution Point'; SiteCode = 'CON' }
        }
        $r = Test-SctSiteSystemRole -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.ServerCount | Should -Be 2
        $r.Data.RoleCount | Should -Be 3
        @($r.Data.Servers[0].Roles).Count | Should -Be 2
    }
    It 'returns Investigate when nothing is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctSiteSystemRole -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctProviderAndDatabase' {
    It 'reads the servers, the database name and the service accounts' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SysResUse') {
                return [pscustomobject]@{ RoleName = 'SMS SQL Server'; NetworkOSPath = '\\SQL01.contoso.com'
                    Props = @(
                        [pscustomobject]@{ PropertyName = 'SQL Server Service Logon Account'; Value = 0; Value2 = 'CONTOSO\svc-sql' }
                        [pscustomobject]@{ PropertyName = 'SQL Server Agent Service Logon Account'; Value = 0; Value2 = 'CONTOSO\svc-sql' })
                    PropLists = @([pscustomobject]@{ PropertyListName = 'Databases'; Values = @('SMS Database', 'SQL01.contoso.com', 'CM_CON') }) }
            }
            [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS Provider'; SiteCode = 'CON' }
            [pscustomobject]@{ ServerName = 'SQL01.contoso.com'; RoleName = 'SMS SQL Server'; SiteCode = 'CON' }
        }
        $r = Test-SctProviderAndDatabase -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Providers | Should -Be 'cm01.contoso.com'
        $r.Data.DatabaseServers | Should -Be 'sql01.contoso.com'
        $r.Data.DatabaseName | Should -Be 'CM_CON'
        $r.Data.SqlServiceAccounts | Should -Be 'CONTOSO\svc-sql'
    }
    It 'reads the database name when the list comes back as one comma-separated value (as a live 2603 site returns it)' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SysResUse') {
                return [pscustomobject]@{ RoleName = 'SMS SQL Server'; NetworkOSPath = '\\CM01.contoso.com'; Props = @()
                    PropLists = @([pscustomobject]@{ PropertyListName = 'Databases'; Values = @('SMS Database, CM01.contoso.com, CM_CON') }) }
            }
            [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS SQL Server'; SiteCode = 'CON' }
        }
        (Test-SctProviderAndDatabase -SiteCode CON).Data.DatabaseName | Should -Be 'CM_CON'
    }
    It 'returns Investigate when neither role is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctProviderAndDatabase -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctCollection' {
    It 'keeps built-in collections apart and adds up maintenance windows' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'SMS00001'; Name = 'All Systems'; CollectionType = 2; IsBuiltIn = $true; ServiceWindowsCount = 0; MemberCount = 10 }
            [pscustomobject]@{ CollectionID = 'CON00010'; Name = 'Servers patch group A'; CollectionType = 2; IsBuiltIn = $false; ServiceWindowsCount = 2; MemberCount = 40 }
            [pscustomobject]@{ CollectionID = 'CON00011'; Name = 'Pilot users'; CollectionType = 1; IsBuiltIn = $false; ServiceWindowsCount = 0; MemberCount = 0 }
        }
        $r = Test-SctCollection -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.BuiltIn | Should -Be 1
        $r.Data.DeviceCollections | Should -Be 1
        $r.Data.UserCollections | Should -Be 1
        $r.Data.EmptyCollections | Should -Be 1
        $r.Data.WithMaintenanceWindows | Should -Be 1
        $r.Data.MaintenanceWindows | Should -Be 2
    }
    It 'works for a site with only built-in collections' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CollectionID = 'SMS00001'; Name = 'All Systems'; CollectionType = 2; IsBuiltIn = $true; ServiceWindowsCount = 0; MemberCount = 10 }
        }
        $r = Test-SctCollection -SiteCode CON
        $r.Data.MaintenanceWindows | Should -Be 0
        $r.Summary | Should -Match '0 collection\(s\) of your own'
    }
    It 'returns Investigate when no collection is returned' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctCollection -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctClientSetting' {
    It 'counts custom settings and those deployed' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ SettingsID = 1; Name = 'Servers'; Type = 1; Priority = 2; Enabled = $true; AssignmentCount = 1 }
            [pscustomobject]@{ SettingsID = 2; Name = 'Kiosk users'; Type = 2; Priority = 1; Enabled = $true; AssignmentCount = 0 }
        }
        $r = Test-SctClientSetting -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 2
        $r.Data.Deployed | Should -Be 1
        $r.Data.Settings[0].Kind | Should -Be 'User'
    }
    It 'reports none' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctClientSetting -SiteCode CON).Summary | Should -Match 'No custom client settings'
    }
}

Describe 'Test-SctConfigurationBaseline' {
    It 'counts baselines and those deployed' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ CI_ID = 1; LocalizedDisplayName = 'Server hardening'; IsAssigned = $true; IsEnabled = $true; AssignedCount = 1 }
            [pscustomobject]@{ CI_ID = 2; LocalizedDisplayName = 'Old test'; IsAssigned = $false; IsEnabled = $true; AssignedCount = 0 }
        }
        $r = Test-SctConfigurationBaseline -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 2
        $r.Data.Deployed | Should -Be 1
        $r.Data.DeployedNames | Should -Be 'Server hardening'
    }
    It 'reports none' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctConfigurationBaseline -SiteCode CON).Data.Count | Should -Be 0
    }
}

Describe 'Test-SctOsDeploymentContent' {
    It 'counts each kind and the boot images made by setup' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_BootImagePackage') {
                [pscustomobject]@{ PackageID = 'CON00002'; DefaultImage = $true }
                [pscustomobject]@{ PackageID = 'CON00003'; DefaultImage = $true }
                [pscustomobject]@{ PackageID = 'CON00020'; DefaultImage = $false }
            }
            elseif ($Query -match 'SMS_DriverPackage') { [pscustomobject]@{ PackageID = 'CON00030' } }
        }
        $r = Test-SctOsDeploymentContent -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.BootImages | Should -Be 3
        $r.Data.BootImagesMadeBySetup | Should -Be 2
        $r.Data.OperatingSystemImages | Should -Be 0
        $r.Data.DriverPackages | Should -Be 1
    }
}

Describe 'Test-SctEntraConnection' {
    It 'reports nothing connected' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctEntraConnection -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Summary | Should -Match 'No Microsoft Entra tenant'
    }
    It 'counts tenants, app registrations and expired secrets' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_AAD_Tenant_Ex') { [pscustomobject]@{ ID = 1 } }
            elseif ($Query -match 'SMS_AAD_Application_Ex') {
                [pscustomobject]@{ ID = 1; IsClientApp = $false; SecretKeyExpiry = [datetime]'2026-01-01' }
                [pscustomobject]@{ ID = 2; IsClientApp = $true; SecretKeyExpiry = $null }
            }
            elseif ($Query -match 'SMS_Azure_CloudService') { [pscustomobject]@{ ID = 1; ServiceType = 2 } }
        }
        $r = Test-SctEntraConnection -SiteCode CON -AsOf ([datetime]'2026-12-07')
        $r.Data.Tenants | Should -Be 1
        $r.Data.AppRegistrations | Should -Be 2
        $r.Data.ExpiredSecrets | Should -Be 1
        $r.Data.CloudServices | Should -Be 1
    }
}

Describe 'Test-SctDistributionPoint' {
    It 'counts PXE, pull and internet-facing distribution points and leaves the PXE password out' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ServerName = 'DP01.CONTOSO.COM'; IsPXE = $true; SupportUnknownMachines = $true; IsPullDP = $false; IsPeerDP = $false; InternetFacing = $false; PXEPassword = 'not-for-the-result' }
            [pscustomobject]@{ ServerName = 'dp02.contoso.com'; IsPXE = $false; SupportUnknownMachines = $false; IsPullDP = $true; IsPeerDP = $false; InternetFacing = $true; PXEPassword = '' }
        }
        $r = Test-SctDistributionPoint -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 2
        $r.Data.Pxe | Should -Be 1
        $r.Data.AnswersUnknownComputers | Should -Be 1
        $r.Data.PullDistributionPoints | Should -Be 1
        $r.Data.InternetFacing | Should -Be 1
        $r.Data.Points[0].Server | Should -Be 'dp01.contoso.com'
        ($r | ConvertTo-Json -Depth 6) | Should -Not -Match 'not-for-the-result'
    }
    It 'reports none' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctDistributionPoint -SiteCode CON).Data.Count | Should -Be 0
    }
}

Describe 'Test-SctRunScript' {
    It 'counts the site''s own scripts and leaves built-in ones out' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ScriptName = 'Restart print spooler'; ApprovalState = 3; Author = 'CONTOSO\\admin1' }
            [pscustomobject]@{ ScriptName = 'Clear cache'; ApprovalState = 0; Author = 'CONTOSO\\admin2' }
            [pscustomobject]@{ ScriptName = 'CMPivot'; ApprovalState = 3; Author = '' }
        }
        $r = Test-SctRunScript -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 2
        $r.Data.Approved | Should -Be 1
        $r.Data.BuiltIn | Should -Be 1
    }
    It 'reports an empty library as a fact' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctRunScript -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 0
    }
}

Describe 'Test-SctThirdPartyUpdateCatalog' {
    It 'reports the setting and the number of catalogs' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_ISVCatalogs') { [pscustomobject]@{ Name = 'A' }; [pscustomobject]@{ Name = 'B' } }
            else { [pscustomobject]@{ ComponentName = 'SMS_WSUS_SYNC_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'EnableThirdPartyUpdates'; Value = 1 }) } }
        }
        $r = Test-SctThirdPartyUpdateCatalog -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Enabled | Should -Be $true
        $r.Data.CatalogsListed | Should -Be 2
    }
    It 'still reports the setting when the catalog list cannot be read' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_ISVCatalogs') { throw 'Generic failure' }
            [pscustomobject]@{ ComponentName = 'SMS_WSUS_SYNC_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'EnableThirdPartyUpdates'; Value = 0 }) }
        }
        $r = Test-SctThirdPartyUpdateCatalog -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Enabled | Should -Be $false
        $r.Summary | Should -Match 'could not be read'
    }
    It 'says so when the setting is not found' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctThirdPartyUpdateCatalog -SiteCode CON).Summary | Should -Match 'was not found'
    }
}

Describe 'Test-SctAntimalwarePolicy' {
    It 'counts custom policies and sees the Endpoint Protection point' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'SMS_SystemResourceList') { [pscustomobject]@{ ServerName = 'CM01.contoso.com'; RoleName = 'SMS Endpoint Protection Point' } }
            else {
                [pscustomobject]@{ SettingsID = 1; Name = 'Servers'; Priority = 1; AssignmentCount = 2 }
                [pscustomobject]@{ SettingsID = 2; Name = 'Unused'; Priority = 2; AssignmentCount = 0 }
            }
        }
        $r = Test-SctAntimalwarePolicy -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.EndpointProtectionPoint | Should -Be $true
        $r.Data.CustomPolicies | Should -Be 2
        $r.Data.Deployed | Should -Be 1
    }
    It 'reports a site without Endpoint Protection' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $r = Test-SctAntimalwarePolicy -SiteCode CON
        $r.Data.EndpointProtectionPoint | Should -Be $false
        $r.Summary | Should -Match 'no Endpoint Protection point'
    }
}

Describe 'Test-SctSigningAndEncryption' {
    It 'reads the four settings as a live 2603 site returned them' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_SITE_COMPONENT_MANAGER'; Props = @(
                    [pscustomobject]@{ PropertyName = 'Enforce Message Signing'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'Enforce Enhanced Hash Algorithm'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'Auto Approval'; Value = 1 }) }
            [pscustomobject]@{ ComponentName = 'SMS_POLICY_PROVIDER'; Props = @([pscustomobject]@{ PropertyName = 'Use Encryption'; Value = 0 }) }
        }
        $r = Test-SctSigningAndEncryption -SiteCode CON
        # Signing and SHA-256 on but encryption off (the product default): Warning.
        $r.Status | Should -Be 'Warning'
        $r.Data.RequireSigning | Should -Be $true
        $r.Data.RequireSha256 | Should -Be $true
        $r.Data.UseEncryption | Should -Be $false
        $r.Data.ClientApproval | Should -Be 'Computers in trusted domains'
        $r.Summary | Should -Match 'Use encryption: off'
    }
    It 'says "not found" for a setting that is missing instead of calling it off' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_SITE_COMPONENT_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'Enforce Message Signing'; Value = 0 }) }
        }
        $r = Test-SctSigningAndEncryption -SiteCode CON
        $r.Status | Should -Be 'Warning'
        $r.Summary | Should -Match 'Require signing: off'
        $r.Summary | Should -Match 'Use encryption: not found'
        $r.Data.ClientApproval | Should -Be 'Unknown'
    }
    It 'returns Investigate when the component is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctSigningAndEncryption -SiteCode CON).Status | Should -Be 'Investigate'
    }
    It 'passes when signing, SHA-256 and encryption are all on' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_SITE_COMPONENT_MANAGER'; Props = @(
                    [pscustomobject]@{ PropertyName = 'Enforce Message Signing'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'Enforce Enhanced Hash Algorithm'; Value = 1 }) }
            [pscustomobject]@{ ComponentName = 'SMS_POLICY_PROVIDER'; Props = @([pscustomobject]@{ PropertyName = 'Use Encryption'; Value = 1 }) }
        }
        (Test-SctSigningAndEncryption -SiteCode CON).Status | Should -Be 'Pass'
    }
    It 'does not warn for a setting that was not found' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ComponentName = 'SMS_SITE_COMPONENT_MANAGER'; Props = @([pscustomobject]@{ PropertyName = 'Enforce Message Signing'; Value = 1 }) }
        }
        (Test-SctSigningAndEncryption -SiteCode CON).Status | Should -Be 'Pass'
    }
}

Describe 'Test-SctUpdateClientSetting' {
    It 'reads the switches' {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            [pscustomobject]@{ ClientComponentName = 'Software Updates'; Flags = 1; Props = @(
                    [pscustomobject]@{ PropertyName = 'WUfBEnabled'; Value = 0 }
                    [pscustomobject]@{ PropertyName = 'O365Management'; Value = 1 }
                    [pscustomobject]@{ PropertyName = 'EnableThirdPartyUpdates'; Value = 0 }) }
        }
        $r = Test-SctUpdateClientSetting -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Enabled | Should -Be $true
        $r.Data.Microsoft365AppUpdates | Should -Be $true
        $r.Data.ThirdPartyUpdates | Should -Be $false
    }
    It 'returns Investigate when the component is missing' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctUpdateClientSetting -SiteCode CON).Status | Should -Be 'Investigate'
    }
}

Describe 'Test-SctReportingPoint' {
    It 'names the reporting point servers' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ ServerName = 'RPT01.CONTOSO.COM'; RoleName = 'SMS SRS Reporting Point'; SiteCode = 'CON' } }
        $r = Test-SctReportingPoint -SiteCode CON
        $r.Status | Should -Be 'Info'
        $r.Data.Count | Should -Be 1
        $r.Data.Servers | Should -Be 'rpt01.contoso.com'
    }
    It 'reports none' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        (Test-SctReportingPoint -SiteCode CON).Summary | Should -Match 'no reporting services point'
    }
}

Describe 'Export-SctSiteDocumentation' {
    It 'writes the JSON and the page, site inventory first, data as tables, text encoded, unread rows apart' {
        $rows = @(
            [pscustomobject]@{ Id = 'SCT.SEC.003'; Name = 'Administrative users'; Area = 'Security'; Status = 'Info'; Summary = '2 users'; SiteCode = 'CON'; Source = ''; Verified = $false
                Data = [pscustomobject]@{ Count = 2; Users = @([pscustomobject]@{ Name = 'CONTOSO\admin1'; Roles = @('Full Administrator') }, [pscustomobject]@{ Name = '<script>'; Roles = @() }) } }
            [pscustomobject]@{ Id = 'SCT.INV.001'; Name = 'Hierarchy'; Area = 'Site inventory'; Status = 'Info'; Summary = 'One primary site'; SiteCode = 'CON'; Source = ''; Verified = $true
                Data = [pscustomobject]@{ Sites = 1; Type = 'Primary' } }
            [pscustomobject]@{ Id = 'SCT.SRV.001'; Name = 'Disks'; Area = 'Site server'; Status = 'Investigate'; Summary = 'Could not run: Access is denied.'; SiteCode = 'CON'; Source = ''; Verified = $false; Data = $null }
        )
        $out = Join-Path $TestDrive 'doc'
        $r = Export-SctSiteDocumentation -Result $rows -Path $out
        $r.Shown | Should -Be 2
        $r.NotRead | Should -Be 1
        $doc = Get-Content -LiteralPath $r.Json -Raw | ConvertFrom-Json
        $doc.Sections[0].Area | Should -Be 'Site inventory'
        $doc.SiteCode | Should -Be 'CON'
        $page = Get-Content -LiteralPath $r.Html -Raw
        $page | Should -Match '(?s)Site inventory</h2>.*Security</h2>.*Not read</h2>'
        $page | Should -Match '<th>Name</th><th>Roles</th>'
        $page | Should -Match '&lt;script&gt;'
        $page | Should -Not -Match '<script>'
        $page | Should -Match 'Access is denied'
    }
    It 'writes an empty page for a run with no rows' {
        $r = Export-SctSiteDocumentation -Result @() -Path (Join-Path $TestDrive 'doc-empty')
        $r.Shown | Should -Be 0
        Test-Path -LiteralPath $r.Html | Should -Be $true
    }
}

Describe 'Export-SctCombinedReport' {
    BeforeAll {
        $script:combinedDir = Join-Path $TestDrive 'combined'
        [void](New-Item -ItemType Directory -Path $script:combinedDir -Force)
        $siteRows = @(
            [pscustomobject]@{ Id = 'SCT.JOIN.001'; Name = 'Device join state'; Area = 'Identity'; Priority = 'High'; Status = 'Info'; Summary = '40 hybrid joined, 10 <AD only>'; SiteCode = 'CON'; Source = ''; DataSource = 'Undocumented'; Verified = $false; VerifiedOn = $null; Data = $null; CheckedAt = (Get-Date) }
            [pscustomobject]@{ Id = 'SCT.SITE.002'; Name = 'Site backup task is enabled'; Area = 'Site'; Priority = 'High'; Status = 'Warning'; Summary = 'The site backup task is off.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = $null; Data = $null; CheckedAt = (Get-Date) }
        )
        $siteRows | Export-SctResult -Path (Join-Path $script:combinedDir 'site.json') | Out-Null
        $packRows = @(
            [pscustomobject]@{ Id = 'MP.CMMIG.3001'; Title = 'Windows devices by join type.'; Result = 'Passed'; Severity = 'Info'; Detail = "**Hybrid joined**: 40`nEntra joined: 5" }
            [pscustomobject]@{ Id = 'MP.CMMIG.4004'; Title = 'A Windows update ring is assigned.'; Result = 'Failed'; Severity = 'High'; Detail = 'No update ring is assigned.' }
        )
        [System.IO.File]::WriteAllText((Join-Path $script:combinedDir 'pack.json'), ($packRows | ConvertTo-Json -Depth 5))
        $script:combinedFile = Export-SctCombinedReport -SiteResultPath (Join-Path $script:combinedDir 'site.json') -PackResultPath (Join-Path $script:combinedDir 'pack.json') -Path (Join-Path $script:combinedDir 'combined.html') -Title 'Contoso combined'
        $script:combinedHtml = Get-Content -LiteralPath $script:combinedFile.FullName -Raw
    }
    It 'writes one page with the three parts' {
        $script:combinedHtml | Should -Match '<h2>Side by side</h2>'
        $script:combinedHtml | Should -Match 'Configuration Manager site: all 2 checks'
        $script:combinedHtml | Should -Match 'Microsoft 365: all 2 tests'
    }
    It 'puts a site check beside its pack test' {
        $script:combinedHtml | Should -Match '(?s)Device join state</strong>.*?SCT\.JOIN\.001.*?MP\.CMMIG\.3001'
    }
    It 'says so when one side of a pair is not in the run' {
        $script:combinedHtml | Should -Match 'SCT\.COMGMT\.002: not in this run'
        $script:combinedHtml | Should -Match 'MP\.CMMIG\.2002: not in this run'
    }
    It 'keeps each side''s own status words' {
        $script:combinedHtml | Should -Match 'class="Warning">Warning: 1<'
        $script:combinedHtml | Should -Match 'class="Failed">Failed: 1<'
    }
    It 'encodes text from the runs and shows pack details as plain text' {
        $script:combinedHtml | Should -Match '&lt;AD only&gt;'
        $script:combinedHtml | Should -Not -Match '\*\*Hybrid joined\*\*'
        $script:combinedHtml | Should -Match 'Hybrid joined: 40<br>Entra joined: 5'
    }
    It 'has a row in the pair table for every topic, with Ids on both sides' {
        InModuleScope SccmToolkit {
            @($script:SctPairTable).Count | Should -BeGreaterThan 5
            @($script:SctPairTable | Where-Object { @($_.SiteIds).Count -eq 0 -or @($_.PackIds).Count -eq 0 }).Count | Should -Be 0
        }
    }
}

Describe 'Get-SctCheck console paths and Export-SctVerificationSheet (draft)' {
    It 'has a console path for every check' {
        @(Get-SctCheck | Where-Object { -not $_.Console -or $_.Console -eq '(no path recorded)' }).Count | Should -Be 0
    }
    It 'writes a worksheet with unverified checks first and an empty Matches column' {
        $rows = @(
            [pscustomobject]@{ Id = 'SCT.OPS.001'; Name = 'Site components are healthy'; Area = 'Site operations'; Status = 'Pass'; Summary = 'All fine'; Verified = $true; VerifiedOn = '2603' }
            [pscustomobject]@{ Id = 'SCT.SITE.002'; Name = 'Site backup task is enabled'; Area = 'Site'; Status = 'Warning'; Summary = 'Off | really'; Verified = $false; VerifiedOn = $null }
        )
        $file = $rows | Export-SctVerificationSheet -Path (Join-Path $TestDrive 'verify.md')
        $text = Get-Content -LiteralPath $file.FullName
        ($text -join "`n") | Should -Match '2 checks, 1 not yet verified'
        $table = @($text | Where-Object { $_ -like '| SCT.*' })
        $table[0] | Should -Match '^\| SCT\.SITE\.002 '
        $table[0] | Should -Match 'Off / really'
        $table[0] | Should -Match 'Site Maintenance'
        $table[1] | Should -Match 'Yes \(2603\) \|  \|$'
    }
}

Describe 'Export-SctApplicationInventory (draft)' {
    BeforeAll {
        $global:SctTestAppXml = @'
<AppMgmtDigest xmlns="http://schemas.microsoft.com/SystemCenterConfigurationManager/2009/AppMgmtDigest">
  <Application><Title>Contoso Reader</Title></Application>
  <DeploymentType>
    <Title>Contoso Reader - MSI</Title>
    <Technology>MSI</Technology>
    <Installer Technology="MSI">
      <Contents><Content><Location>\\cm01.contoso.com\source\reader\</Location></Content></Contents>
      <DetectAction><Provider>MSI</Provider><Args><Arg Name="ProductCode" Type="String">{11111111-2222-3333-4444-555555555555}</Arg></Args></DetectAction>
      <InstallAction><Provider>MSI</Provider><Args>
        <Arg Name="InstallCommandLine" Type="String">msiexec /i "reader.msi" /q</Arg>
        <Arg Name="ExecutionContext" Type="String">System</Arg></Args></InstallAction>
      <UninstallAction><Provider>MSI</Provider><Args><Arg Name="UninstallCommandLine" Type="String">msiexec /x {11111111-2222-3333-4444-555555555555} /q</Arg></Args></UninstallAction>
    </Installer>
  </DeploymentType>
  <DeploymentType>
    <Title>Contoso Reader - script</Title>
    <Technology>Script</Technology>
    <Installer Technology="Script">
      <DetectAction><Provider>Local</Provider></DetectAction>
      <InstallAction><Args><Arg Name="InstallCommandLine" Type="String">setup.exe /S</Arg></Args></InstallAction>
    </Installer>
  </DeploymentType>
</AppMgmtDigest>
'@
    }
    AfterAll { Remove-Variable -Name SctTestAppXml -Scope Global -ErrorAction SilentlyContinue }
    It 'writes one row per deployment type with commands, content and detection' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ LocalizedDisplayName = 'Contoso Reader'; SoftwareVersion = '1.0'; Manufacturer = 'Contoso'; IsDeployed = $true; IsExpired = $false; IsSuperseded = $false } }
        Mock -ModuleName SccmToolkit Get-SctApplicationXml { $global:SctTestAppXml }
        $rows = @(Export-SctApplicationInventory -SiteCode CON -Path (Join-Path $TestDrive 'inv') -PassThru 6>$null)
        $rows.Count | Should -Be 2
        $rows[0].Application | Should -Be 'Contoso Reader'
        $rows[0].Technology | Should -Be 'MSI'
        $rows[0].InstallCommand | Should -Be 'msiexec /i "reader.msi" /q'
        $rows[0].UninstallCommand | Should -Match '^msiexec /x'
        $rows[0].ContentSource | Should -Be '\\cm01.contoso.com\source\reader\'
        $rows[0].Detection | Should -Match '^MSI product code'
        $rows[0].RunsAs | Should -Be 'System'
        $rows[1].Detection | Should -Be 'Rules (file, registry or installer)'
        $rows[1].UninstallCommand | Should -Be ''
        @(Import-Csv (Join-Path $TestDrive 'inv\applications.csv')).Count | Should -Be 2
        (Get-Content (Join-Path $TestDrive 'inv\applications.json') -Raw | ConvertFrom-Json).Applications.Count | Should -Be 2
    }
    It 'keeps a row, with the reason, when a definition cannot be read' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ LocalizedDisplayName = 'Broken app'; SoftwareVersion = ''; Manufacturer = ''; IsDeployed = $false; IsExpired = $false; IsSuperseded = $false } }
        Mock -ModuleName SccmToolkit Get-SctApplicationXml { throw 'Generic failure' }
        $rows = @(Export-SctApplicationInventory -SiteCode CON -Path (Join-Path $TestDrive 'inv2') -PassThru 6>$null)
        $rows.Count | Should -Be 1
        $rows[0].Note | Should -Match 'Definition not read: Generic failure'
    }
    It 'writes a header-only file for a site with no application' {
        Mock -ModuleName SccmToolkit Get-SctCimData { }
        $files = @(Export-SctApplicationInventory -SiteCode CON -Path (Join-Path $TestDrive 'inv3') 6>$null)
        $files.Count | Should -Be 2
        (Get-Content (Join-Path $TestDrive 'inv3\applications.csv') -Raw) | Should -Match '^Application,Version'
    }
}

Describe 'Get-SctLeftBehind' {
    BeforeAll {
        $script:LeftRows = @(
            [pscustomobject]@{ Id = 'MP.CMMIG.2001'; Result = 'Passed'; Detail = "Intune lists 6 Windows devices.`n`n| Managed by | Devices |`n| --- | --- |`n| Configuration Manager and Intune (co-managed) | 3 |`n| Configuration Manager only, shown through tenant attach | 1 |`n| Intune only | 2 |`n| Other or unknown | 0 |"; Recommendation = '' }
            [pscustomobject]@{ Id = 'MP.CMMIG.3005'; Result = 'Investigate'; Detail = '2 of 4 enabled Windows devices (50%) are Microsoft Entra hybrid joined. Each still needs a domain controller.'; Recommendation = 'Plan the move of each device.' }
            [pscustomobject]@{ Id = 'MP.CMMIG.3004'; Result = 'Passed'; Detail = "Directory synchronisation from Active Directory is **off**.`n`n| What | Value |`n| --- | --- |`n| Last synchronisation | never |`n| Users synchronised from Active Directory | 0 |"; Recommendation = '' }
            [pscustomobject]@{ Id = 'MP.CMMIG.4014'; Result = 'Passed'; Detail = '3 Group Policy object(s) have been imported into Group Policy analytics; 2 of them were linked.'; Recommendation = '' }
            [pscustomobject]@{ Id = 'MP.CMMIG.4016'; Result = 'Passed'; Detail = '34 setting(s) in 2 of 3 imported Group Policy object(s) have no Intune equivalent according to Group Policy analytics.'; Recommendation = '' }
        )
    }
    It 'reads each line from the wording of its test' {
        $lines = @(Get-SctLeftBehind -PackResult $script:LeftRows)
        $lines.Count | Should -Be 5
        $lines[0].State | Should -Be 'Still to do'
        $lines[0].Found | Should -Match '^3 co-managed and 1 managed by Configuration Manager only'
        $lines[1].State | Should -Be 'Still to do'
        $lines[1].Found | Should -Match '^2 of 4 enabled'
        $lines[1].WhatToDo | Should -Be 'Plan the move of each device.'
        $lines[2].State | Should -Be 'Done'
        $lines[3].State | Should -Be 'Still to do'
        $lines[3].Found | Should -Match '^34 setting\(s\) in 2 of 3'
        $lines[4].State | Should -Be 'Not checked'
    }
    It 'says Could not tell, never Done, when a test is missing, could not run or reads differently' {
        @(Get-SctLeftBehind -PackResult @() | Where-Object { $_.State -eq 'Done' }).Count | Should -Be 0
        $rows = @(
            [pscustomobject]@{ Id = 'MP.CMMIG.2001'; Result = 'Investigate'; Detail = 'To verify: this test could not run. Forbidden.' }
            [pscustomobject]@{ Id = 'MP.CMMIG.3005'; Result = 'Skipped'; Detail = 'Microsoft Entra ID holds no enabled Windows device objects.' }
            [pscustomobject]@{ Id = 'MP.CMMIG.3004'; Result = 'Passed'; Detail = 'some other wording' }
            [pscustomobject]@{ Id = 'MP.CMMIG.4014'; Result = 'Investigate'; Detail = 'No Group Policy object has been imported into Group Policy analytics, so Intune cannot yet say.' }
        )
        $lines = @(Get-SctLeftBehind -PackResult $rows)
        @($lines | Select-Object -First 4 | Where-Object { $_.State -ne 'Could not tell' }).Count | Should -Be 0
    }
    It 'counts the client line from device result files' {
        $folder = Join-Path $TestDrive 'left-devices'
        $null = New-Item -ItemType Directory -Path $folder
        Set-Content -LiteralPath (Join-Path $folder 'PC1.json') -Value '{"ComputerName":"PC1","Results":[{"Id":"SCT.DEV.017","Status":"Info"}]}'
        Set-Content -LiteralPath (Join-Path $folder 'PC2.json') -Value '{"ComputerName":"PC2","Results":[{"Id":"SCT.DEV.017","Status":"Warning"}]}'
        Set-Content -LiteralPath (Join-Path $folder 'PC3.json') -Value '{"ComputerName":"PC3","Results":[{"Id":"SCT.DEV.017","Status":"Pass"}]}'
        $line = @(Get-SctLeftBehind -PackResult @() -DeviceResultPath $folder)[4]
        $line.State | Should -Be 'Still to do'
        $line.Found | Should -Match 'Of 3 device\(s\) that reported: the client is installed on 1, and 1 more'
    }
    It 'still finds, in the pack''s own test files, the wording it reads (change both together)' {
        $tests = Join-Path $PSScriptRoot '..\maester-pack\configmgr-migration\tests'
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.2001.ps1') -Raw) | Should -Match ([regex]::Escape('(co-managed) | $($counts.CoManaged) |'))
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.2001.ps1') -Raw) | Should -Match ([regex]::Escape('tenant attach | $($counts.TenantAttachedOnly) |'))
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.3005.ps1') -Raw) | Should -Match ([regex]::Escape('"$($hybrid.Count) of $($devices.Count) enabled Windows devices'))
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.3004.ps1') -Raw) | Should -Match ([regex]::Escape('Users synchronised from Active Directory | $($synced.Count) |'))
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.4014.ps1') -Raw) | Should -Match ([regex]::Escape('"No Group Policy object has been imported'))
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.4016.ps1') -Raw) | Should -Match ([regex]::Escape('"Intune supports every setting'))
        (Get-Content -LiteralPath (Join-Path $tests 'Test.MP.CMMIG.4016.ps1') -Raw) | Should -Match ([regex]::Escape('"$sum setting(s) in $($rows.Count) of $($reports.Count) imported'))
        (Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\maester-pack\configmgr-migration\helpers\Add-CmMigrationCouldNotRun.ps1') -Raw) | Should -Match 'could not run'
    }
}

Describe 'Export-SctIntuneReport: Left behind and What to do' {
    It 'adds both when asked and when the rows carry a recommendation, with links made clickable' {
        $file = Join-Path $TestDrive 'pack-advice.json'
        Set-Content -LiteralPath $file -Value '[{"Id":"MP.CMMIG.4002","Title":"A compliance policy exists","Result":"Failed","Severity":"High","Detail":"None found.","Recommendation":"Create one: [Compliance policies](https://learn.microsoft.com/intune/x) <now>"}]'
        $page = Get-Content -LiteralPath (Export-SctIntuneReport -PackResultPath $file -Path (Join-Path $TestDrive 'advice.html') -IncludeLeftBehind).FullName -Raw
        $page | Should -Match '<h2>Left behind</h2>'
        $page | Should -Match '<th>What to do</th>'
        $page | Should -Match '<a href="https://learn.microsoft.com/intune/x">Compliance policies</a> &lt;now&gt;'
        $plain = Get-Content -LiteralPath (Export-SctIntuneReport -PackResultPath $file -Path (Join-Path $TestDrive 'plain.html')).FullName -Raw
        $plain | Should -Not -Match 'Left behind'
    }
}

Describe 'What to do per check' {
    It 'has advice for exactly the 26 checks that carry a fix rating, each ending with a Microsoft link' {
        $with = @(Get-SctCheck | Where-Object { "$($_.WhatToDo)" })
        $with.Count | Should -Be 26
        foreach ($check in $with) { $check.WhatToDo | Should -Match 'See https://learn\.microsoft\.com/\S+$' }
        $generator = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\tools\Build-SctMaesterPack.ps1') -Raw
        foreach ($check in $with) { $generator | Should -Match ([regex]::Escape("'$($check.Id)'")) }
    }
    It 'is written into the Remediation action of the matching imported test page' {
        $page = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\maester-pack\configmgr-migration\tests\Test.MP.CMMIG.9001.md') -Raw
        $page | Should -Match 'Compare the date support ends with the date the migration is planned to finish'
        $page | Should -Match '\[Microsoft''s documentation\]\(https://learn\.microsoft\.com/'
    }
}

Describe 'Export-SctHtmlReport: what to do' {
    It 'says what to do under a Fail or Warning finding, and not under a Pass' {
        $rows = @(
            [pscustomobject]@{ Id = 'SCT.CLOUD.004'; Name = 'Clients talk over HTTPS or Enhanced HTTP'; Area = 'Cloud attach'; Priority = 'High'; Status = 'Fail'; Summary = 'Plain HTTP is allowed.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = (Get-Date) }
            [pscustomobject]@{ Id = 'SCT.SITE.001'; Name = 'Site version is in support'; Area = 'Site'; Priority = 'Medium'; Status = 'Pass'; Summary = 'Supported.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = $null; CheckedAt = (Get-Date) }
        )
        $page = Get-Content -LiteralPath ($rows | Export-SctHtmlReport -Path (Join-Path $TestDrive 'todo.html')).FullName -Raw
        $page | Should -Match 'What to do:</b> Turn on Enhanced HTTP now'
        $page | Should -Match '<a href="https://learn\.microsoft\.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http">Microsoft''s documentation</a>\.'
        ([regex]::Matches($page, 'What to do:')).Count | Should -Be 1
    }
}

Describe 'The verified table holds versions, nothing else' {
    It 'names a Configuration Manager version (four digits) for every verified check, and exactly five checks' {
        $verified = @(Get-SctCheck | Where-Object { $_.Verified })
        $verified.Count | Should -Be 5
        foreach ($check in $verified) { $check.VerifiedOn | Should -Match '^\d{4}$' }
    }
    It 'gives the verified checks their reviewed advice too' {
        (Get-SctCheck | Where-Object { $_.Id -eq 'SCT.CLIENT.001' }).WhatToDo | Should -Match '^First, turn off the fallback to NTLM now'
        (Get-SctCheck | Where-Object { $_.Id -eq 'SCT.OPS.001' }).WhatToDo | Should -Match '^For a site that is being migrated, fix only the components'
    }
}
