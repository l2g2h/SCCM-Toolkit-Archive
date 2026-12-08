# Unit tests for the device module. They never read this computer: every reader is replaced with made-up data.
# Run: Invoke-Pester -Path .\tests

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit.Device\SccmToolkit.Device.psd1') -Force
}

Describe 'SccmToolkit.Device' {
    BeforeEach {
        # A healthy, co-managed, hybrid joined Contoso device. Each test replaces the one reader it is about.
        $global:SctDevTestCalls = @()
        # Settings live in the block at the top of the script. Tests change them in the loaded module and this
        # puts the original values back before every test.
        $global:SctDevModule = Get-Module SccmToolkit.Device
        if (-not $global:SctDevOriginal) { $global:SctDevOriginal = & $global:SctDevModule { $copy = @{}; foreach ($k in $script:SctDeviceDefault.Keys) { $copy[$k] = $script:SctDeviceDefault[$k] }; $copy } }
        & $global:SctDevModule { foreach ($k in $global:SctDevOriginal.Keys) { $script:SctDeviceDefault[$k] = $global:SctDevOriginal[$k] } }
        function global:Set-SctDevTestSetting { param([hashtable] $Value) $global:SctDevNew = $Value; & $global:SctDevModule { foreach ($k in $global:SctDevNew.Keys) { $script:SctDeviceDefault[$k] = $global:SctDevNew[$k] } } }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService {
            if ($Name -eq 'BITS' -or $Name -eq 'wuauserv') { return [pscustomobject]@{ Name = $Name; Status = 'Stopped'; StartType = 'Manual' } }
            [pscustomobject]@{ Name = $Name; Status = 'Running'; StartType = 'Automatic' }
        }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim {
            if ($ClassName -eq 'SMS_Client') { return [pscustomobject]@{ ClientVersion = '5.00.9128.1007' } }
            if ($ClassName -eq 'SMS_Authority') { return [pscustomobject]@{ Name = 'SMS:CON'; CurrentManagementPoint = 'mp01.contoso.com' } }
            if ($ClassName -eq 'InventoryActionStatus') { return [pscustomobject]@{ LastCycleStartedDate = (Get-Date).AddDays(-2) } }
            if ($ClassName -eq 'CacheConfig') { return [pscustomobject]@{ Size = 5120; Location = 'C:\Windows\ccmcache' } }
            if ($ClassName -eq 'Win32_LogicalDisk') { return [pscustomobject]@{ DeviceID = 'C:'; FreeSpace = 64GB } }
            if ($ClassName -eq 'Win32_NetworkAdapterConfiguration') { return [pscustomobject]@{ IPAddress = @('10.0.0.25') } }
            if ($ClassName -eq 'Win32_OperatingSystem') { return [pscustomobject]@{ LastBootUpTime = (Get-Date).AddDays(-1) } }
            if ($ClassName -eq 'Win32_ComputerSystem') { return [pscustomobject]@{ PartOfDomain = $true } }
        }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue {
            if ($Name -eq 'ProvisioningMode') { return 'false' }
            if ($Name -eq 'CoManagementFlags') { return 8213 }
            if ($Name -eq 'LogMaxSize') { return 4096000 }
            if ($Name -eq 'LogMaxHistory') { return 2 }
            return $null
        }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistrySubKey { [pscustomobject]@{ ProviderID = 'MS DM Server' } }
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $false }
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceCommand {
            if ($FilePath -eq 'winmgmt.exe') { return 'WMI repository is consistent' }
            '   AzureAdJoined : YES', '   DomainJoined : YES', '   TenantName : Contoso'
        }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCertificateList {
            if ($Store -eq 'My') { return [pscustomobject]@{ Store = 'My'; Subject = 'CN=device'; Issuer = 'CN=MS-Organization-Access'; NotAfter = (Get-Date).AddDays(300) } }
            [pscustomobject]@{ Store = 'SMS'; Subject = 'CN=SMS'; Issuer = 'CN=SMS'; NotAfter = (Get-Date).AddDays(900) }
        }
        Mock -ModuleName SccmToolkit.Device Set-SctDeviceServiceState { $global:SctDevTestCalls += "Set $Name $StartupType" }
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceClientMethod { $global:SctDevTestCalls += "Method $MethodName" }
        Mock -ModuleName SccmToolkit.Device Send-SctDeviceWebRequest { $global:SctDevTestCalls += "Post $Uri" }
        Mock -ModuleName SccmToolkit.Device Start-SctDeviceProcess { $global:SctDevTestCalls += "Run $ArgumentList"; 0 }
        Mock -ModuleName SccmToolkit.Device Wait-SctDevice { }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceHostName { 'pc001.contoso.com' }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceDnsAddress { '10.0.0.25' }
        Mock -ModuleName SccmToolkit.Device Set-SctDeviceCacheSize { $global:SctDevTestCalls += "Cache $SizeMB" }
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceComplianceRefresh { $global:SctDevTestCalls += 'Refresh' }
        Mock -ModuleName SccmToolkit.Device Remove-SctDeviceItem { $global:SctDevTestCalls += "Delete $Path" }
        Mock -ModuleName SccmToolkit.Device Copy-SctDeviceItem { $global:SctDevTestCalls += "Copy $Path" }
        Mock -ModuleName SccmToolkit.Device Set-SctDeviceClientLogSize { $global:SctDevTestCalls += "LogSize $Bytes" }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceLastUpdateScan { (Get-Date).ToUniversalTime().AddDays(-2) }
    }
    AfterAll {
        if ($global:SctDevOriginal) { & $global:SctDevModule { foreach ($k in $global:SctDevOriginal.Keys) { $script:SctDeviceDefault[$k] = $global:SctDevOriginal[$k] } } }
        Remove-Variable -Name SctDevTestCalls, SctDevOriginal, SctDevModule, SctDevNew -Scope Global -ErrorAction SilentlyContinue
        Remove-Item -Path Function:\Set-SctDevTestSetting -ErrorAction SilentlyContinue
    }

    It 'lists 23 checks, 9 repairs and 6 changes, each tied to a listed check' {
        @(Get-SctDeviceCheck).Count | Should -Be 23
        @(Get-SctDeviceRepair | Where-Object { $_.Kind -eq 'Repair' }).Count | Should -Be 9
        @(Get-SctDeviceRepair | Where-Object { $_.Kind -eq 'Change' }).Count | Should -Be 6
        @(Get-SctDeviceCheck | Where-Object { $_.Priority -notin @('High', 'Medium', 'Low') }).Count | Should -Be 0
        (Test-SctDeviceClientService).Priority | Should -Be 'High'
        $ids = @(Get-SctDeviceCheck | ForEach-Object { $_.Id })
        foreach ($r in Get-SctDeviceRepair) { $ids -contains $r.CheckId | Should -Be $true }
    }
    It 'reports nothing broken on a healthy device' {
        $rows = @(Invoke-SctDeviceCheck -NoSave)
        $rows.Count | Should -Be 23
        @($rows | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Warning' -or $_.Status -eq 'Investigate' }).Count | Should -Be 0
    }
    It 'reports the client version as a fact when no minimum is set, and warns below a minimum' {
        (Test-SctDeviceClientVersion).Status | Should -Be 'Info'
        $s = @{ MinimumClientVersion = '5.00.9146.1000' }
        (Test-SctDeviceClientVersion -Setting $s).Status | Should -Be 'Warning'
        $s = @{ MinimumClientVersion = '5.00.9128.1007' }
        (Test-SctDeviceClientVersion -Setting $s).Status | Should -Be 'Pass'
    }
    It 'skips client checks when the client is not installed' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { $null }
        (Test-SctDeviceClientVersion).Status | Should -Be 'Skipped'
        (Test-SctDeviceClientService).Status | Should -Be 'Skipped'
        (Test-SctDeviceProvisioningMode).Status | Should -Be 'Skipped'
        (Test-SctDeviceDependentService).Status | Should -Be 'Fail'
    }
    It 'fails when the client service is stopped' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { [pscustomobject]@{ Name = $Name; Status = 'Stopped'; StartType = 'Automatic' } }
        (Test-SctDeviceClientService).Status | Should -Be 'Fail'
    }
    It 'fails on an inconsistent WMI repository and asks for a look at unknown wording' {
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceCommand { 'WMI repository is INCONSISTENT' }
        (Test-SctDeviceWmiRepository).Status | Should -Be 'Fail'
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceCommand { 'Das WMI-Repository ist konsistent' }
        (Test-SctDeviceWmiRepository).Status | Should -Be 'Investigate'
    }
    It 'fails when a dependent service is disabled' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { [pscustomobject]@{ Name = $Name; Status = 'Stopped'; StartType = 'Disabled' } }
        $r = Test-SctDeviceDependentService
        $r.Status | Should -Be 'Fail'
        @($r.Data.Problem).Count | Should -Be 4
    }
    It 'warns on old or missing hardware inventory' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim { [pscustomobject]@{ LastCycleStartedDate = (Get-Date).AddDays(-40) } }
        (Test-SctDeviceHardwareInventory).Status | Should -Be 'Warning'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim { }
        (Test-SctDeviceHardwareInventory).Status | Should -Be 'Warning'
    }
    It 'fails in provisioning mode' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue { 'true' }
        (Test-SctDeviceProvisioningMode).Status | Should -Be 'Fail'
    }
    It 'warns on a pending restart and on low disk space' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        (Test-SctDevicePendingRestart).Status | Should -Be 'Warning'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim { [pscustomobject]@{ DeviceID = 'C:'; FreeSpace = 3GB } }
        (Test-SctDeviceDiskSpace).Status | Should -Be 'Warning'
    }
    It 'decodes the co-management value' {
        $r = Test-SctDeviceCoManagement
        $r.Data.CoManaged | Should -Be $true
        @($r.Data.Workloads) -contains 'Windows Update policies' | Should -Be $true
        @($r.Data.Workloads) -contains 'Compliance policies' | Should -Be $false
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue { $null }
        (Test-SctDeviceCoManagement).Data.CoManaged | Should -Be $false
    }
    It 'warns when the device has no Intune enrollment' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistrySubKey { [pscustomobject]@{ ProviderID = 'Other' } }
        (Test-SctDeviceMdmEnrollment).Status | Should -Be 'Warning'
    }
    It 'words the join state and keeps no tenant name' {
        $r = Test-SctDeviceJoinState
        $r.Data.State | Should -Be 'Microsoft Entra hybrid joined'
        ($r | ConvertTo-Json -Depth 5) | Should -Not -Match 'Contoso'
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceCommand { 'no such lines' }
        (Test-SctDeviceJoinState).Status | Should -Be 'Investigate'
    }
    It 'reports the cloud Kerberos trust tickets without judging them' {
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceCommand { @('  AzureAdPrt : YES', '  CloudTgt : YES', '  OnPremTgt : NO', '  TenantName : Contoso') }
        $r = Test-SctDeviceCloudKerberosTicket
        $r.Status | Should -Be 'Info'
        $r.Data.CloudTgt | Should -Be $true
        $r.Data.OnPremTgt | Should -Be $false
        ($r | ConvertTo-Json -Depth 5) | Should -Not -Match 'Contoso'
        Mock -ModuleName SccmToolkit.Device Invoke-SctDeviceCommand { '  AzureAdPrt : NO' }
        $r = Test-SctDeviceCloudKerberosTicket
        $r.Status | Should -Be 'Info'
        $r.Summary | Should -Match 'signed-in user'
    }
    It 'warns when Windows has not restarted within the limit' {
        (Test-SctDeviceLastRestart).Status | Should -Be 'Pass'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim { [pscustomobject]@{ LastBootUpTime = (Get-Date).AddDays(-20) } }
        $r = Test-SctDeviceLastRestart
        $r.Status | Should -Be 'Warning'
        $r.Summary | Should -Match '20 days ago \(limit 7\)'
    }
    It 'warns with names when Device Manager reports a problem, and leaves out nothing else' {
        (Test-SctDeviceDriverProblem).Status | Should -Be 'Pass'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim { [pscustomobject]@{ Name = 'Contoso Network Adapter'; ConfigManagerErrorCode = 28 } }
        $r = Test-SctDeviceDriverProblem
        $r.Status | Should -Be 'Warning'
        $r.Summary | Should -Match 'Contoso Network Adapter \(code 28\)'
    }
    It 'warns on a small client log limit and sets it only when the repair is named' {
        (Test-SctDeviceClientLogSize).Status | Should -Be 'Pass'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue {
            if ($Name -eq 'LogMaxSize') { return 250000 }
            if ($Name -eq 'LogMaxHistory') { return 1 }
            if ($Name -eq 'ProvisioningMode') { return 'false' }
            if ($Name -eq 'CoManagementFlags') { return 8213 }
            return $null
        }
        (Test-SctDeviceClientLogSize).Status | Should -Be 'Warning'
        $null = @(Invoke-SctDeviceCheck -NoSave)
        $global:SctDevTestCalls -join ';' | Should -Not -Match 'LogSize'
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ClientLogSize -Confirm:$false)
        $global:SctDevTestCalls -join ';' | Should -Match 'LogSize 4096000'
    }
    It 'warns on an old or missing update scan and investigates when the agent cannot be asked' {
        (Test-SctDeviceUpdateScanAge).Status | Should -Be 'Pass'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceLastUpdateScan { (Get-Date).ToUniversalTime().AddDays(-45) }
        (Test-SctDeviceUpdateScanAge).Status | Should -Be 'Warning'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceLastUpdateScan { $null }
        (Test-SctDeviceUpdateScanAge).Status | Should -Be 'Warning'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceLastUpdateScan { throw 'Class not registered' }
        (Test-SctDeviceUpdateScanAge).Status | Should -Be 'Investigate'
    }
    It 'deletes the local policy file only when named and the scan is old; the guarded form keeps a copy and refuses without a domain' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { "$Path" -like '*registry.pol' }
        # A healthy scan: a named repair does nothing.
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair UpdateScanPolicyFile -Confirm:$false)
        $global:SctDevTestCalls -join ';' | Should -Not -Match 'registry.pol'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceLastUpdateScan { (Get-Date).ToUniversalTime().AddDays(-45) }
        # Not named: nothing.
        $null = @(Invoke-SctDeviceCheck -NoSave)
        $global:SctDevTestCalls -join ';' | Should -Not -Match 'registry.pol'
        # Guarded form on a domain-joined device: copy, delete, gpupdate.
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair UpdateScanPolicyFile -Confirm:$false)
        $calls = $global:SctDevTestCalls -join ';'
        $calls | Should -Match 'Copy .*registry\.pol;Delete .*registry\.pol;Run /force'
        # Guarded form without a domain: refused.
        $global:SctDevTestCalls = @()
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim {
            if ($ClassName -eq 'Win32_ComputerSystem') { return [pscustomobject]@{ PartOfDomain = $false } }
            if ($ClassName -eq 'SMS_Client') { return [pscustomobject]@{ ClientVersion = '5.00.9128.1007' } }
            if ($ClassName -eq 'Win32_OperatingSystem') { return [pscustomobject]@{ LastBootUpTime = (Get-Date).AddDays(-1) } }
        }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair UpdateScanPolicyFile -Confirm:$false)
        $global:SctDevTestCalls -join ';' | Should -Not -Match 'registry.pol'
        # Classic form: any device, no copy.
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair UpdateScanPolicyFileAnyDevice -Confirm:$false)
        $calls = $global:SctDevTestCalls -join ';'
        $calls | Should -Match 'Delete .*registry\.pol'
        $calls | Should -Not -Match 'Copy '
    }
    It 'fails on an expired certificate and warns on one expiring soon' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCertificateList { [pscustomobject]@{ Store = $Store; Subject = 'CN=x'; Issuer = 'CN=Microsoft Intune MDM Device CA'; NotAfter = (Get-Date).AddDays(-3) } }
        (Test-SctDeviceCertificate).Status | Should -Be 'Fail'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCertificateList { [pscustomobject]@{ Store = $Store; Subject = 'CN=x'; Issuer = 'CN=Microsoft Intune MDM Device CA'; NotAfter = (Get-Date).AddDays(10) } }
        (Test-SctDeviceCertificate).Status | Should -Be 'Warning'
    }
    It 'warns when every update class points at WSUS' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue {
            if ($Name -eq 'WUServer') { return 'http://wsus01.contoso.com:8530' }
            if ($Name -eq 'UseWUServer') { return 1 }
            if ($Name -like 'SetPolicyDriven*') { return 1 }
            if ($Name -eq 'UseUpdateClassPolicySource') { return 1 }
            $null
        }
        (Test-SctDeviceUpdateSource).Status | Should -Be 'Warning'
    }
    It 'warns on a partial scan source configuration and on a missing primary switch' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue { if ($Name -eq 'SetPolicyDrivenUpdateSourceForFeatureUpdates') { return 0 }; $null }
        (Test-SctDeviceUpdateSource).Summary | Should -Match 'Only 1 of the 4'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue { if ($Name -like 'SetPolicyDriven*') { return 0 }; $null }
        (Test-SctDeviceUpdateSource).Summary | Should -Match 'primary switch'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue { if ($Name -like 'SetPolicyDriven*') { return 0 }; if ($Name -eq 'UseUpdateClassPolicySource') { return 1 }; $null }
        (Test-SctDeviceUpdateSource).Status | Should -Be 'Info'
    }
    It 'turns a check that throws into Investigate' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCim { throw 'Invalid namespace' }
        $rows = @(Invoke-SctDeviceCheck -NoSave)
        @($rows | Where-Object { $_.Id -eq 'SCT.DEV.001' })[0].Status | Should -Be 'Investigate'
    }
    It 'never repairs when no repair is named' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { [pscustomobject]@{ Name = $Name; Status = 'Stopped'; StartType = 'Disabled' } }
        $null = @(Invoke-SctDeviceCheck -NoSave)
        @($global:SctDevTestCalls).Count | Should -Be 0
    }
    It 'runs only the named repair, and only when its check found the problem' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { [pscustomobject]@{ Name = $Name; Status = 'Stopped'; StartType = 'Disabled' } }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ClientService -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Set CcmExec Automatic'
    }
    It 'does not run a named repair on a healthy device' {
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ClientService, ProvisioningMode, HardwareInventory -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 0
    }
    It 'changes nothing with -WhatIf' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceRegistryValue { 'true' }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ProvisioningMode -WhatIf)
        @($global:SctDevTestCalls).Count | Should -Be 0
    }
    It 'runs a named repair on a healthy device only with -Force, and nothing with -Force alone' {
        $null = @(Invoke-SctDeviceCheck -NoSave -Force -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 0
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair HardwareInventory -Force -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Method TriggerSchedule'
    }
    It 'keeps exported files under the 200 KB limit of Intune platform scripts' {
        $out = Join-Path ([IO.Path]::GetTempPath()) ("sctexp" + [guid]::NewGuid().ToString('N'))
        $files = @(Export-SctDeviceScript -Target IntuneRemediation -Repair ClientService, WmiRepository, DependentService, HardwareInventory, ProvisioningMode -Force -OutputPath $out)
        foreach ($f in @($files | Where-Object { $_ -match '\.ps1$' })) { ((Get-Item -LiteralPath $f).Length -lt 200KB) | Should -Be $true }
        (Get-Content -LiteralPath (@($files | Where-Object { $_ -match 'Remediate' })[0]) -Raw) | Should -Match '(?m)^\$rows = @\(Invoke-SctDeviceCheck -Repair @\(.+\) -Force '
        { Export-SctDeviceScript -Target GroupPolicy -Force -OutputPath $out } | Should -Throw
        Remove-Item -LiteralPath $out -Recurse -Force
    }
    It 'gathers a folder of device results into one page and one CSV' {
        $in = Join-Path ([IO.Path]::GetTempPath()) ("sctin" + [guid]::NewGuid().ToString('N'))
        $out = Join-Path ([IO.Path]::GetTempPath()) ("sctout" + [guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $in
        foreach ($n in 'PC001', 'PC002') {
            [pscustomobject]@{ Tool = 'SccmToolkit.Device'; Version = '0.1.0'; ComputerName = $n; RanAt = '2026-12-07T10:00:00'
                Results = @([pscustomobject]@{ Id = 'SCT.DEV.002'; Name = 'Client service'; Status = 'Fail'; Summary = 'Stopped <b>' }, [pscustomobject]@{ Id = 'SCT.DEV.009'; Name = 'Restart'; Status = 'Pass'; Summary = 'ok' })
                Repairs = @([pscustomobject]@{ Name = 'ClientService'; Outcome = 'Ran'; Message = 'done' }) } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $in "$n.json")
        }
        Set-Content -LiteralPath (Join-Path $in 'other.json') -Value '{"a":1}'
        $r = Export-SctDeviceReport -Path $in -OutputPath $out
        $r.Devices | Should -Be 2
        $r.Unread | Should -Be 1
        $page = Get-Content -LiteralPath $r.Html -Raw
        $page | Should -Match 'PC002'
        $page | Should -Match 'Stopped &lt;b&gt;'
        @(Import-Csv -LiteralPath $r.Csv).Count | Should -Be 4
        Remove-Item -LiteralPath $in, $out -Recurse -Force
    }
    It 'reports leftovers as a fact with the client, a warning without it, and passes on a clean device' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        (Test-SctDeviceClientRemnant).Status | Should -Be 'Info'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { $null }
        $r = Test-SctDeviceClientRemnant
        $r.Status | Should -Be 'Warning'
        $r.Data.RemnantCount | Should -Be 8
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $false }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceCertificateList { }
        (Test-SctDeviceClientRemnant).Status | Should -Be 'Pass'
    }
    It 'never removes the client unless RemoveClient is named, and -WhatIf removes nothing' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ClientService -Force -Confirm:$false)
        @($global:SctDevTestCalls | Where-Object { $_ -like 'Run*' -or $_ -like 'Delete*' }).Count | Should -Be 0
        $global:SctDevTestCalls = @()
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair RemoveClient -WhatIf)
        @($global:SctDevTestCalls).Count | Should -Be 0
    }
    It 'runs the supported uninstall when RemoveClient is named' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        Set-SctDevTestSetting @{ RemovalTimeoutMinutes = 1 }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair RemoveClient -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Run /uninstall'
    }
    It 'refuses clean-up steps while the client is installed' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair RemoveClientFolders, RemoveClientRegistry, RemoveClientCertificates -Force -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 0
    }
    It 'deletes only the named kind of leftover once the client is gone' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { $null }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair RemoveClientRegistry -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 3
        @($global:SctDevTestCalls | Where-Object { $_ -notlike 'Delete HKLM:*' }).Count | Should -Be 0
    }
    It 'runs a repair listed in the block at the top of the script' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { [pscustomobject]@{ Name = $Name; Status = 'Stopped'; StartType = 'Disabled' } }
        Set-SctDevTestSetting @{ Repair = @('ClientService') }
        $null = @(Invoke-SctDeviceCheck -NoSave -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Set CcmExec Automatic'
    }
    It 'has no settings file parameter on the run and export commands' {
        (Get-Command Invoke-SctDeviceCheck).Parameters.ContainsKey('SettingsPath') | Should -Be $false
        (Get-Command Export-SctDeviceScript).Parameters.ContainsKey('SettingsPath') | Should -Be $false
    }
    It 'does not reinstall a healthy client, and never unless ReinstallClient is named' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ReinstallClient -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 0
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { $null }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ClientService -Confirm:$false)
        @($global:SctDevTestCalls | Where-Object { $_ -like 'Run*' }).Count | Should -Be 0
    }
    It 'reinstalls a missing client with the management point and the install properties from the settings' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceService { if ($Name -eq 'CcmExec') { return $null }; [pscustomobject]@{ Name = $Name; Status = 'Running'; StartType = 'Automatic' } }
        Set-SctDevTestSetting @{ InstallTimeoutMinutes = 1; ClientManagementPoint = 'mp01.contoso.com'; ClientInstallProperty = @('SMSSITECODE=CON') }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ReinstallClient -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Run /mp:mp01.contoso.com SMSSITECODE=CON'
    }
    It 'reinstalls a client below the minimum version and refuses when ccmsetup.exe cannot be found' {
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $true }
        Set-SctDevTestSetting @{ MinimumClientVersion = '5.00.9146.1000' }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ReinstallClient -Confirm:$false)
        @($global:SctDevTestCalls | Where-Object { $_ -like 'Run*' }).Count | Should -Be 1
        $global:SctDevTestCalls = @()
        Mock -ModuleName SccmToolkit.Device Test-SctDevicePath { $false }
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ReinstallClient -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 0
    }
    It 'refuses ReinstallClient together with RemoveClient' {
        { Invoke-SctDeviceCheck -NoSave -Repair ReinstallClient, RemoveClient } | Should -Throw
    }
    It 'warns on a stale DNS record and asks for a look when the name does not resolve' {
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceDnsAddress { '10.0.0.99' }
        (Test-SctDeviceDnsRecord).Status | Should -Be 'Warning'
        Mock -ModuleName SccmToolkit.Device Get-SctDeviceDnsAddress { throw 'No such host is known' }
        (Test-SctDeviceDnsRecord).Status | Should -Be 'Investigate'
    }
    It 'judges the cache size only when one is expected, and sets it only when the repair is named' {
        (Test-SctDeviceClientCache).Status | Should -Be 'Info'
        Set-SctDevTestSetting @{ ClientCacheSizeMB = 10240 }
        $rows = @(Invoke-SctDeviceCheck -NoSave)
        @($rows | Where-Object { $_.Id -eq 'SCT.DEV.008' })[0].Status | Should -Be 'Warning'
        @($global:SctDevTestCalls).Count | Should -Be 0
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair ClientCacheSize -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Cache 10240'
    }
    It 'refreshes the compliance state only when named' {
        $null = @(Invoke-SctDeviceCheck -NoSave -Confirm:$false)
        @($global:SctDevTestCalls).Count | Should -Be 0
        $null = @(Invoke-SctDeviceCheck -NoSave -Repair RefreshComplianceState -Confirm:$false)
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Refresh'
    }
    It 'refuses an unknown repair name' {
        { Invoke-SctDeviceCheck -NoSave -Repair Everything } | Should -Throw
    }
    It 'saves results locally and posts only to an https address' {
        $dir = Join-Path ([IO.Path]::GetTempPath()) ("sctdev" + [guid]::NewGuid().ToString('N'))
        Set-SctDevTestSetting @{ LocalPath = $dir; ResultUri = 'https://results.contoso.com/api' }
        $null = @(Invoke-SctDeviceCheck)
        Test-Path (Join-Path $dir 'results.json') | Should -Be $true
        Test-Path (Join-Path $dir 'device.log') | Should -Be $true
        @($global:SctDevTestCalls) -join '|' | Should -Be 'Post https://results.contoso.com/api'
        $global:SctDevTestCalls = @()
        Set-SctDevTestSetting @{ LocalPath = $dir; ResultUri = 'http://results.contoso.com/api' }
        $null = @(Invoke-SctDeviceCheck)
        @($global:SctDevTestCalls).Count | Should -Be 0
        Remove-Item -LiteralPath $dir -Recurse -Force
    }
    It 'writes one short summary line' {
        $line = Get-SctDeviceSummaryLine -Result @(Invoke-SctDeviceCheck -NoSave)
        $line | Should -Match '^SccmToolkit device'
        $line.Length -le 2000 | Should -Be $true
    }
    It 'exports a detect file alone without repairs, and a pair with the named repair only' {
        $out = Join-Path ([IO.Path]::GetTempPath()) ("sctexp" + [guid]::NewGuid().ToString('N'))
        $files = @(Export-SctDeviceScript -Target IntuneRemediation -OutputPath $out)
        @($files | Where-Object { $_ -match 'Remediate' }).Count | Should -Be 0
        $files = @(Export-SctDeviceScript -Target IntuneRemediation -Repair ClientService -OutputPath $out)
        $fix = Get-Content -LiteralPath (@($files | Where-Object { $_ -match 'Remediate' })[0]) -Raw
        $fix | Should -Match "(?m)^\`$rows = @\(Invoke-SctDeviceCheck -Repair @\('ClientService'\) "
        $fix | Should -Not -Match "-Repair @\('ClientService', "
        $det = Get-Content -LiteralPath (@($files | Where-Object { $_ -match 'Detect' })[0]) -Raw
        $det | Should -Match "'SCT.DEV.002'"
        $det | Should -Match '(?m)^\$rows = @\(Invoke-SctDeviceCheck\)'
        $det | Should -Not -Match '(?m)^\$rows = @\(Invoke-SctDeviceCheck -Repair'
        Remove-Item -LiteralPath $out -Recurse -Force
    }
    It 'asks for the target when none is given' {
        Mock -ModuleName SccmToolkit.Device Read-SctDeviceChoice { '3' }
        $out = Join-Path ([IO.Path]::GetTempPath()) ("sctexp" + [guid]::NewGuid().ToString('N'))
        $files = @(Export-SctDeviceScript -OutputPath $out)
        ($files -join '|') | Should -Match 'ConfigMgrRunScript'
        Remove-Item -LiteralPath $out -Recurse -Force
    }
}
