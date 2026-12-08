# SccmToolkit.Device: checks, and opt-in repairs, that run ON a Windows device (not against the site).
# MIT License. Works on Windows PowerShell 5.1 and PowerShell 7. ASCII only.
#
# Shape of this file
#   1. DEFAULTS            every limit and switch, in one block at the top (edit here, or override with a JSON file)
#   2. tables              the list of checks and the list of repairs
#   3. readers             the only functions that touch the device; tests replace them with made-up data
#   4. checks              one function per check, read-only, each returns one result row
#   5. repairs             one function per repair; none runs unless it is NAMED on the command line
#   6. run and export      Invoke-SctDeviceCheck, Export-SctDeviceScript and their helpers
#
# The same text is used two ways: imported as a module, or copied into one self-contained .ps1 by
# Export-SctDeviceScript (Intune, Run Scripts, a package and Group Policy can only carry single files).

Set-StrictMode -Version 2.0

# =====================================================================================================
# 1. DEFAULTS. Every limit, path and switch is set HERE and nowhere else: there is no settings file
#    (maintainer's decision, 2026-12-07). For another customer's values, edit a copy of this script.
#    REPAIRS are switched on in three places only: the Repair line in this block, -Repair on the command
#    line, or the names given at export.
# =====================================================================================================
$script:SctDeviceDefault = [ordered]@{
    Repair                   = @()   # repairs and changes to allow on every run, e.g. @('ClientService'). Empty = none.
                                     # Names: see Get-SctDeviceRepair.
    MinimumClientVersion     = ''    # e.g. '5.00.9128.1007'. Empty = report the version, judge nothing.
    MaxHardwareInventoryDays = 10    # warn when the last hardware inventory is older (classic client-health default)
    MinFreeDiskGB            = 10    # warn when the system drive has less free space (classic client-health default)
    CertificateWarningDays   = 30    # warn when a management certificate expires within this many days
    ClientCacheSizeMB        = 0     # the cache limit clients should have, in MB. 0 = report the size, judge nothing.
    MaxDaysSinceRestart      = 7     # warn when Windows has not restarted for longer (classic client-health default)
    ClientLogSizeKB          = 4096  # warn when the client's log files are capped below this (classic client-health default); the repair ClientLogSize sets it
    MaxUpdateScanDays        = 30    # warn when the last successful Windows Update scan is older (classic client-health default)
    RemovalTimeoutMinutes    = 15    # how long RemoveClient waits for the client service to disappear
    ClientSetupPath          = ''    # where ReinstallClient finds ccmsetup.exe: a folder or the full path, e.g. '\server\SMS_CON\Client'.
                                     # Empty = use %windir%\ccmsetup\ccmsetup.exe if a previous install left it; otherwise refuse.
    ClientManagementPoint    = ''    # added as /mp:<name> so ccmsetup downloads the client files from that management point
    ClientInstallProperty    = @()   # install properties, e.g. @('SMSSITECODE=CON', 'FSP=fsp01.contoso.com')
    InstallTimeoutMinutes    = 30    # how long ReinstallClient waits for the client service to run
    SkipCheck                = @()   # check Ids to leave out, e.g. @('SCT.DEV.010')
    LocalPath                = ''    # folder for results.json and device.log. Empty = %ProgramData%\SccmToolkit\Device
    ResultShare              = ''    # \\server\share to copy the results file to. Empty = off.
    ResultUri                = ''    # https address to post the results to as JSON. Empty = off.
}
$script:SctDeviceVersion = '0.2.0'

# =====================================================================================================
# 2. Tables
# =====================================================================================================
$script:SctDeviceCheckTable = @(
    [pscustomobject]@{ Id = 'SCT.DEV.001'; Command = 'Test-SctDeviceClientVersion';      Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.002'; Command = 'Test-SctDeviceClientService';      Area = 'Client health'; Priority = 'High' }
    [pscustomobject]@{ Id = 'SCT.DEV.003'; Command = 'Test-SctDeviceWmiRepository';      Area = 'Client health'; Priority = 'High' }
    [pscustomobject]@{ Id = 'SCT.DEV.004'; Command = 'Test-SctDeviceSiteAssignment';     Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.005'; Command = 'Test-SctDeviceDependentService';   Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.006'; Command = 'Test-SctDeviceHardwareInventory';  Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.007'; Command = 'Test-SctDeviceProvisioningMode';   Area = 'Client health'; Priority = 'High' }
    [pscustomobject]@{ Id = 'SCT.DEV.008'; Command = 'Test-SctDeviceClientCache';        Area = 'Client health'; Priority = 'Low' }
    [pscustomobject]@{ Id = 'SCT.DEV.009'; Command = 'Test-SctDevicePendingRestart';     Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.010'; Command = 'Test-SctDeviceDiskSpace';          Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.011'; Command = 'Test-SctDeviceCoManagement';       Area = 'Co-management and join'; Priority = 'Low' }
    [pscustomobject]@{ Id = 'SCT.DEV.012'; Command = 'Test-SctDeviceMdmEnrollment';      Area = 'Co-management and join'; Priority = 'High' }
    [pscustomobject]@{ Id = 'SCT.DEV.013'; Command = 'Test-SctDeviceJoinState';          Area = 'Co-management and join'; Priority = 'Low' }
    [pscustomobject]@{ Id = 'SCT.DEV.014'; Command = 'Test-SctDeviceCertificate';        Area = 'Co-management and join'; Priority = 'High' }
    [pscustomobject]@{ Id = 'SCT.DEV.015'; Command = 'Test-SctDeviceUpdateSource';       Area = 'Ready to remove the client'; Priority = 'High' }
    [pscustomobject]@{ Id = 'SCT.DEV.016'; Command = 'Test-SctDeviceIntuneExtension';    Area = 'Ready to remove the client'; Priority = 'Low' }
    [pscustomobject]@{ Id = 'SCT.DEV.017'; Command = 'Test-SctDeviceClientRemnant';      Area = 'Ready to remove the client'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.018'; Command = 'Test-SctDeviceDnsRecord';          Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.019'; Command = 'Test-SctDeviceCloudKerberosTicket'; Area = 'Co-management and join'; Priority = 'Low' }
    # 020 to 023: from the classic client-health list; checks and priorities chosen by the maintainer 2026-12-08.
    [pscustomobject]@{ Id = 'SCT.DEV.020'; Command = 'Test-SctDeviceLastRestart';        Area = 'Client health'; Priority = 'Medium' }
    [pscustomobject]@{ Id = 'SCT.DEV.021'; Command = 'Test-SctDeviceDriverProblem';      Area = 'Client health'; Priority = 'Low' }
    [pscustomobject]@{ Id = 'SCT.DEV.022'; Command = 'Test-SctDeviceClientLogSize';      Area = 'Client health'; Priority = 'Low' }
    [pscustomobject]@{ Id = 'SCT.DEV.023'; Command = 'Test-SctDeviceUpdateScanAge';      Area = 'Client health'; Priority = 'Medium' }
)

# What the Configuration Manager client leaves on a device. Microsoft documents the uninstall command and nothing
# about leftovers; this list is general product knowledge and is the only place the leftovers are named.
$script:SctDeviceRemnant = [ordered]@{
    Folders      = @('%windir%\CCM', '%windir%\ccmsetup', '%windir%\ccmcache')
    Files        = @('%windir%\SMSCFG.ini')
    Registry     = @('HKLM:\SOFTWARE\Microsoft\CCM', 'HKLM:\SOFTWARE\Microsoft\CCMSetup', 'HKLM:\SOFTWARE\Microsoft\SMS')
    Certificates = @('SMS')
}

# Priority: High = stops management or a cutover; Medium = needs cleanup or a decision; Low = a fact for planning.
# The values above were accepted by the maintainer on 2026-12-07, to be reviewed after the first real run.

# A repair belongs to exactly one check and runs only when (a) it was named and (b) that check found the problem.
$script:SctDeviceRepairTable = @(
    [pscustomobject]@{ Name = 'ClientService';     Kind = 'Repair'; CheckId = 'SCT.DEV.002'; Command = 'Repair-SctDeviceClientService';     Does = 'Sets the SMS Agent Host service to start automatically and starts it.' }
    [pscustomobject]@{ Name = 'WmiRepository';     Kind = 'Repair'; CheckId = 'SCT.DEV.003'; Command = 'Repair-SctDeviceWmiRepository';     Does = 'Runs winmgmt /salvagerepository.' }
    [pscustomobject]@{ Name = 'DependentService';  Kind = 'Repair'; CheckId = 'SCT.DEV.005'; Command = 'Repair-SctDeviceDependentService';  Does = 'Takes BITS, Windows Update, WMI and Cryptographic Services out of the Disabled state.' }
    [pscustomobject]@{ Name = 'HardwareInventory'; Kind = 'Repair'; CheckId = 'SCT.DEV.006'; Command = 'Repair-SctDeviceHardwareInventory'; Does = 'Asks the client to run a hardware inventory cycle now.' }
    [pscustomobject]@{ Name = 'ProvisioningMode';  Kind = 'Repair'; CheckId = 'SCT.DEV.007'; Command = 'Repair-SctDeviceProvisioningMode';  Does = 'Takes the client out of provisioning mode.' }
    [pscustomobject]@{ Name = 'ClientCacheSize';   Kind = 'Repair'; CheckId = 'SCT.DEV.008'; Command = 'Repair-SctDeviceClientCacheSize';   Does = 'Sets the client cache limit to ClientCacheSizeMB.' }
    [pscustomobject]@{ Name = 'ClientLogSize';     Kind = 'Repair'; CheckId = 'SCT.DEV.022'; Command = 'Repair-SctDeviceClientLogSize';     Does = 'Sets the size limit of the client''s log files to ClientLogSizeKB.' }
    [pscustomobject]@{ Name = 'UpdateScanPolicyFile';          Kind = 'Repair'; CheckId = 'SCT.DEV.023'; Command = 'Repair-SctDeviceUpdateScanPolicyFile';          Does = 'On a domain-joined device only: keeps a copy of the local Group Policy file (registry.pol), deletes it and runs gpupdate /force.' }
    [pscustomobject]@{ Name = 'UpdateScanPolicyFileAnyDevice'; Kind = 'Repair'; CheckId = 'SCT.DEV.023'; Command = 'Repair-SctDeviceUpdateScanPolicyFileAnyDevice'; Does = 'As the classic client-health tool: deletes the local Group Policy file (registry.pol) on any device, keeps no copy, and runs gpupdate /force.' }
    [pscustomobject]@{ Name = 'RefreshComplianceState'; Kind = 'Change'; CheckId = 'SCT.DEV.002'; Command = 'Update-SctDeviceComplianceState'; Does = 'Asks the client to send its full software update compliance state to the site again.' }
    # Kind 'Change': removes something for good. Same rule (must be named), but the step itself decides whether it
    # applies, because "the client is installed" is a fact, not a fault.
    [pscustomobject]@{ Name = 'ReinstallClient';          Kind = 'Change'; CheckId = 'SCT.DEV.001'; Command = 'Install-SctDeviceClient';           Does = 'Runs ccmsetup.exe to install or reinstall the client when it is missing, its service will not run, or it is below MinimumClientVersion.' }
    [pscustomobject]@{ Name = 'RemoveClient';             Kind = 'Change'; CheckId = 'SCT.DEV.017'; Command = 'Remove-SctDeviceClient';            Does = 'Runs the supported uninstall, ccmsetup.exe /uninstall, waits for the client service to go, and checks what is left.' }
    [pscustomobject]@{ Name = 'RemoveClientFolders';      Kind = 'Change'; CheckId = 'SCT.DEV.017'; Command = 'Remove-SctDeviceClientFolder';      Does = 'Deletes leftover client folders and SMSCFG.ini. Refused while the client is installed.' }
    [pscustomobject]@{ Name = 'RemoveClientRegistry';     Kind = 'Change'; CheckId = 'SCT.DEV.017'; Command = 'Remove-SctDeviceClientRegistry';    Does = 'Deletes leftover client registry keys. Refused while the client is installed.' }
    [pscustomobject]@{ Name = 'RemoveClientCertificates'; Kind = 'Change'; CheckId = 'SCT.DEV.017'; Command = 'Remove-SctDeviceClientCertificate'; Does = 'Deletes the client''s own certificates (store SMS). Refused while the client is installed.' }
)

$script:SctDeviceTargetTable = @(
    [pscustomobject]@{ Name = 'IntuneRemediation';  Text = 'Intune Remediations (a detect file and a repair file)' }
    [pscustomobject]@{ Name = 'IntuneWin32';        Text = 'Intune Win32 app (a folder to wrap with the Win32 Content Prep Tool)' }
    [pscustomobject]@{ Name = 'ConfigMgrRunScript'; Text = 'Configuration Manager Run Scripts (one file to import and approve)' }
    [pscustomobject]@{ Name = 'ConfigMgrPackage';   Text = 'Configuration Manager package or application (a folder and a command line)' }
    [pscustomobject]@{ Name = 'GroupPolicy';        Text = 'Group Policy startup script or scheduled task (a file for a share)' }
)

# =====================================================================================================
# 3. Readers. Nothing else in this file touches the device. Internal: not exported.
# =====================================================================================================
function Get-SctDeviceCim {
    <#
    .SYNOPSIS
    Reads a WMI class on this device. Throws when the namespace or class cannot be read.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Namespace, [Parameter(Mandatory = $true)][string] $ClassName, [string] $Filter)
    if ($Filter) { Get-CimInstance -Namespace $Namespace -ClassName $ClassName -Filter $Filter -ErrorAction Stop }
    else { Get-CimInstance -Namespace $Namespace -ClassName $ClassName -ErrorAction Stop }
}

function Get-SctDeviceRegistryValue {
    <#
    .SYNOPSIS
    Reads one registry value. Returns $null when the key or the value does not exist.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Path, [Parameter(Mandatory = $true)][string] $Name)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $item = Get-ItemProperty -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($null -eq $item) { return $null }
    $prop = $item.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $null }
    $prop.Value
}

function Get-SctDeviceRegistrySubKey {
    <#
    .SYNOPSIS
    Returns the values of every key directly under a registry key, one object per key. Empty when there are none.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    foreach ($key in @(Get-ChildItem -LiteralPath $Path -ErrorAction SilentlyContinue)) {
        Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
    }
}

function Test-SctDevicePath {
    <#
    .SYNOPSIS
    True when a registry key or file path exists.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Path)
    Test-Path -LiteralPath $Path
}

function Get-SctDeviceService {
    <#
    .SYNOPSIS
    Returns Name, Status and StartType of a Windows service as text, or $null when the service does not exist.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Name)
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if ($null -eq $svc) { return $null }
    [pscustomobject]@{ Name = $svc.Name; Status = "$($svc.Status)"; StartType = "$($svc.StartType)" }
}

function Invoke-SctDeviceCommand {
    <#
    .SYNOPSIS
    Runs a Windows command-line tool and returns its output lines.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $FilePath, [string[]] $ArgumentList)
    & $FilePath @ArgumentList 2>&1 | ForEach-Object { "$_" }
}

function Get-SctDeviceCertificateList {
    <#
    .SYNOPSIS
    Returns Subject, Issuer and NotAfter of the certificates in a local machine store. Never returns thumbprints or keys.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Store)
    $path = "Cert:\LocalMachine\$Store"
    if (-not (Test-Path -LiteralPath $path)) { return }
    foreach ($c in @(Get-ChildItem -LiteralPath $path -ErrorAction SilentlyContinue)) {
        [pscustomobject]@{ Store = $Store; Subject = $c.Subject; Issuer = $c.Issuer; NotAfter = $c.NotAfter }
    }
}

function Set-SctDeviceServiceState {
    <#
    .SYNOPSIS
    Changes a service's start type and optionally starts it. Used by repairs only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Name, [string] $StartupType, [switch] $Start)
    if ($StartupType) { Set-Service -Name $Name -StartupType $StartupType -ErrorAction Stop }
    if ($Start) { Start-Service -Name $Name -ErrorAction Stop }
}

function Invoke-SctDeviceClientMethod {
    <#
    .SYNOPSIS
    Calls a method of the client's SMS_Client WMI class. Used by repairs only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $MethodName, [hashtable] $Arguments)
    Invoke-CimMethod -Namespace 'root\ccm' -ClassName 'SMS_Client' -MethodName $MethodName -Arguments $Arguments -ErrorAction Stop
}

function Get-SctDeviceLastUpdateScan {
    <#
    .SYNOPSIS
    Returns when the Windows Update agent last finished a scan successfully, or $null when it never has.
    .DESCRIPTION
    Reads LastSearchSuccessDate from the Windows Update agent's own object (Microsoft.Update.AutoUpdate,
    interface IAutomaticUpdatesResults). The agent keeps the time in UTC. Wrapped so tests can replace it.
    #>
    [CmdletBinding()]
    param()
    $agent = New-Object -ComObject 'Microsoft.Update.AutoUpdate' -ErrorAction Stop
    $value = $agent.Results.LastSearchSuccessDate
    if ($null -eq $value) { return $null }
    $date = [datetime]$value
    # The agent reports "never" as its zero date (the year 1899).
    if ($date.Year -lt 2000) { return $null }
    [datetime]::SpecifyKind($date, [System.DateTimeKind]::Utc)
}

function Set-SctDeviceClientLogSize {
    <#
    .SYNOPSIS
    Writes the client's log size limit (bytes) to the registry. Used by the repair ClientLogSize only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int] $Bytes)
    Set-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\CCM\Logging\@Global' -Name 'LogMaxSize' -Value $Bytes -Type DWord -ErrorAction Stop
}

function Set-SctDeviceCacheSize {
    <#
    .SYNOPSIS
    Sets the client cache limit in MB. Used by the repair ClientCacheSize only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int] $SizeMB)
    Get-CimInstance -Namespace 'root\ccm\SoftMgmtAgent' -ClassName 'CacheConfig' -ErrorAction Stop | Set-CimInstance -Property @{ Size = [uint32]$SizeMB } -ErrorAction Stop
}

function Invoke-SctDeviceComplianceRefresh {
    <#
    .SYNOPSIS
    Calls the client's RefreshServerComplianceState. Used by the change RefreshComplianceState only.
    #>
    [CmdletBinding()]
    param()
    $store = New-Object -ComObject 'Microsoft.CCM.UpdatesStore' -ErrorAction Stop
    $store.RefreshServerComplianceState()
}

function Get-SctDeviceHostName {
    <#
    .SYNOPSIS
    Returns this computer's full DNS name.
    #>
    [CmdletBinding()]
    param()
    [System.Net.Dns]::GetHostEntry('').HostName
}

function Get-SctDeviceDnsAddress {
    <#
    .SYNOPSIS
    Returns the addresses DNS gives for a name, as text. Throws when the name does not resolve.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Name)
    [System.Net.Dns]::GetHostAddresses($Name) | ForEach-Object { $_.IPAddressToString }
}

function Start-SctDeviceProcess {
    <#
    .SYNOPSIS
    Starts a program, waits for it to end and returns its exit code. Used by RemoveClient only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $FilePath, [string[]] $ArgumentList)
    $proc = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
    $proc.ExitCode
}

function Wait-SctDevice {
    <#
    .SYNOPSIS
    Waits a number of seconds. A function of its own so tests do not really wait.
    #>
    [CmdletBinding()]
    param([int] $Seconds = 10)
    Start-Sleep -Seconds $Seconds
}

function Remove-SctDeviceItem {
    <#
    .SYNOPSIS
    Deletes a folder, file, registry key or certificate store content. Used by the three clean-up steps only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Path, [switch] $ChildrenOnly)
    if ($ChildrenOnly) { Get-ChildItem -LiteralPath $Path -ErrorAction Stop | Remove-Item -Force -ErrorAction Stop -WhatIf:$false -Confirm:$false }
    else { Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Stop -WhatIf:$false -Confirm:$false }
}

function Copy-SctDeviceItem {
    <#
    .SYNOPSIS
    Copies one file. Used by the repair UpdateScanPolicyFile only, to keep the file it is about to delete.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Path, [Parameter(Mandatory = $true)][string] $Destination)
    Copy-Item -LiteralPath $Path -Destination $Destination -Force -ErrorAction Stop -WhatIf:$false -Confirm:$false
}

function Send-SctDeviceWebRequest {
    <#
    .SYNOPSIS
    Posts text to a web address. Used for the optional results post only.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Uri, [Parameter(Mandatory = $true)][string] $Body)
    Invoke-RestMethod -Uri $Uri -Method Post -Body $Body -ContentType 'application/json' -TimeoutSec 30 -ErrorAction Stop | Out-Null
}

function Read-SctDeviceChoice {
    <#
    .SYNOPSIS
    Asks the person at the keyboard a question and returns what they typed.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Prompt)
    Read-Host -Prompt $Prompt
}

# =====================================================================================================
# Shared helpers. Internal.
# =====================================================================================================
function Get-SctDeviceSetting {
    <#
    .SYNOPSIS
    Returns the settings in force: a copy of the DEFAULTS block at the top of this file.
    .DESCRIPTION
    There is no settings file. The copy is a plain hashtable so a check can be handed other values in a test.
    #>
    [CmdletBinding()]
    param()
    $setting = @{}
    foreach ($k in $script:SctDeviceDefault.Keys) { $setting[$k] = $script:SctDeviceDefault[$k] }
    $setting['SkipCheck'] = @($setting['SkipCheck'])
    $setting['Repair'] = @($setting['Repair'])
    if (-not $setting['LocalPath']) {
        $root = $env:ProgramData
        if (-not $root) { $root = [IO.Path]::GetTempPath() }
        $setting['LocalPath'] = Join-Path (Join-Path $root 'SccmToolkit') 'Device'
    }
    $setting
}

function New-SctDeviceResult {
    <#
    .SYNOPSIS
    Builds the result row every device check returns. Same status words as the site checks.
    .DESCRIPTION
    Pass = looked, nothing to do. Warning = needs a decision or cleanup. Fail = broken now. Info = a fact, no
    judgement. Investigate = the check could not read what it needs. Skipped = nothing to judge on this device
    (for example the Configuration Manager client is not installed).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $Id,
        [Parameter(Mandatory = $true)][string] $Name,
        [Parameter(Mandatory = $true)][ValidateSet('Pass', 'Warning', 'Fail', 'Info', 'Investigate', 'Skipped')][string] $Status,
        [Parameter(Mandatory = $true)][string] $Summary,
        [string] $Source,
        $Data
    )
    $row = @($script:SctDeviceCheckTable | Where-Object { $_.Id -eq $Id })
    $area = ''
    $priority = ''
    $repair = ''
    if ($row.Count -gt 0) { $area = $row[0].Area; $priority = $row[0].Priority }
    $r = @($script:SctDeviceRepairTable | Where-Object { $_.CheckId -eq $Id })
    if ($r.Count -gt 0) { $repair = (@($r | ForEach-Object { $_.Name }) -join ', ') }
    [pscustomobject]@{
        Id           = $Id
        Name         = $Name
        Area         = $area
        Priority     = $priority
        Status       = $Status
        Summary      = $Summary
        ComputerName = $env:COMPUTERNAME
        Source       = $Source
        Repair       = $repair
        Data         = $Data
        CheckedAt    = (Get-Date).ToString('s')
    }
}

function Test-SctDeviceClientPresent {
    <#
    .SYNOPSIS
    True when the Configuration Manager client service (CcmExec) exists on this device.
    #>
    [CmdletBinding()]
    param()
    $null -ne (Get-SctDeviceService -Name 'CcmExec')
}

function New-SctDeviceNoClientResult {
    <#
    .SYNOPSIS
    The row a client-only check returns when the Configuration Manager client is not installed.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Id, [Parameter(Mandatory = $true)][string] $Name)
    New-SctDeviceResult -Id $Id -Name $Name -Status Skipped -Summary 'The Configuration Manager client is not installed on this device, so there is nothing to judge.'
}

# =====================================================================================================
# 4. Checks. Read-only. Each returns one row.
# =====================================================================================================
function Test-SctDeviceClientVersion {
    <#
    .SYNOPSIS
    SCT.DEV.001. Is the Configuration Manager client installed, and which version?
    .DESCRIPTION
    READS: service CcmExec; WMI root\ccm, class SMS_Client, property ClientVersion.
    DECIDES: Skipped when no client. Info with the version when MinimumClientVersion is empty. Otherwise Pass when
    the version is at or above it, Warning when below.
    WHY: an old client is the usual reason co-management settings do not arrive on a device.
    .NOTES
    Not yet run on a real device. The minimum version is the maintainer's to set; none is assumed.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/upgrade/upgrade-clients
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.001'; $name = 'Configuration Manager client is at the expected version'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/upgrade/upgrade-clients'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $client = @(Get-SctDeviceCim -Namespace 'root\ccm' -ClassName 'SMS_Client')
    $version = ''
    if ($client.Count -gt 0) { $version = "$($client[0].ClientVersion)" }
    if (-not $version) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary 'The client service exists but the client did not report a version.'
    }
    $min = "$($Setting['MinimumClientVersion'])"
    $data = [pscustomobject]@{ ClientVersion = $version; MinimumClientVersion = $min }
    if (-not $min) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "Client version $version. No minimum version is set, so nothing is judged."
    }
    if ([version]$version -ge [version]$min) {
        return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "Client version $version is at or above $min."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Client version $version is below $min."
}

function Test-SctDeviceClientService {
    <#
    .SYNOPSIS
    SCT.DEV.002. Is the SMS Agent Host service running and set to start automatically?
    .DESCRIPTION
    READS: service CcmExec (status, start type).
    DECIDES: Skipped when no client. Fail when the service is not running or is disabled. Warning when it runs but
    is not set to Automatic. Pass otherwise.
    WHY: nothing else the client does works while this service is down.
    .NOTES
    Repair: ClientService (only when named). Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/monitor-clients
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.002'; $name = 'Client service is running and starts automatically'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/monitor-clients'
    $svc = Get-SctDeviceService -Name 'CcmExec'
    if ($null -eq $svc) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $data = [pscustomobject]@{ Status = $svc.Status; StartType = $svc.StartType }
    if ($svc.Status -ne 'Running' -or $svc.StartType -eq 'Disabled') {
        return New-SctDeviceResult -Id $id -Name $name -Status Fail -Source $src -Data $data -Summary "The SMS Agent Host service is $($svc.Status), start type $($svc.StartType)."
    }
    if ($svc.StartType -notmatch '^Automatic') {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "The SMS Agent Host service is running but its start type is $($svc.StartType)."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'The SMS Agent Host service is running and starts automatically.'
}

function Test-SctDeviceWmiRepository {
    <#
    .SYNOPSIS
    SCT.DEV.003. Does Windows report its WMI repository as consistent?
    .DESCRIPTION
    READS: output of winmgmt.exe /verifyrepository.
    DECIDES: Pass when the output says the repository is consistent. Fail when it says inconsistent. Investigate
    for any other output (for example a Windows display language this check does not recognise).
    WHY: the client keeps its state in WMI; a damaged repository breaks inventory, policy and deployments.
    .NOTES
    Repair: WmiRepository (only when named). The wording match is English only. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/win32/wmisdk/winmgmt
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.003'; $name = 'WMI repository is consistent'
    $src = 'https://learn.microsoft.com/windows/win32/wmisdk/winmgmt'
    $text = (@(Invoke-SctDeviceCommand -FilePath 'winmgmt.exe' -ArgumentList '/verifyrepository') -join ' ').Trim()
    $data = [pscustomobject]@{ Output = $text }
    if ($text -match '(?i)inconsistent') {
        return New-SctDeviceResult -Id $id -Name $name -Status Fail -Source $src -Data $data -Summary 'Windows reports the WMI repository as inconsistent.'
    }
    if ($text -match '(?i)is consistent') {
        return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'Windows reports the WMI repository as consistent.'
    }
    New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Data $data -Summary "The repository check gave an answer this check does not recognise: $text"
}

function Test-SctDeviceSiteAssignment {
    <#
    .SYNOPSIS
    SCT.DEV.004. Which site is the client assigned to, and which management point does it use?
    .DESCRIPTION
    READS: WMI root\ccm, class SMS_Authority (Name, CurrentManagementPoint).
    DECIDES: Skipped when no client. Fail when the client has no assigned site. Info otherwise.
    WHY: a client without a site receives no policy; the management point name shows where it reports.
    .NOTES
    The result holds the site code and a server name: keep results out of public places. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/assign-clients-to-a-site
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.004'; $name = 'Client is assigned to a site'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/assign-clients-to-a-site'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $auth = @(Get-SctDeviceCim -Namespace 'root\ccm' -ClassName 'SMS_Authority')
    if ($auth.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Fail -Source $src -Summary 'The client is not assigned to any site.'
    }
    $site = ("$($auth[0].Name)" -replace '^SMS:', '')
    $mp = "$($auth[0].CurrentManagementPoint)"
    $data = [pscustomobject]@{ SiteCode = $site; ManagementPoint = $mp }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "Assigned to site $site, management point '$mp'."
}

function Test-SctDeviceDependentService {
    <#
    .SYNOPSIS
    SCT.DEV.005. Are the Windows services the client depends on available?
    .DESCRIPTION
    READS: services BITS, wuauserv (Windows Update), Winmgmt (WMI), CryptSvc (Cryptographic Services).
    DECIDES: Fail when any of them is missing or disabled. Pass otherwise. A stopped service that can start on
    demand is normal and is not judged.
    WHY: content download, update scans and policy all go through these services, with or without the client.
    .NOTES
    Repair: DependentService (only when named). Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/prerequisites-for-deploying-clients-to-windows-computers
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.005'; $name = 'Services the client depends on are not disabled'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/prerequisites-for-deploying-clients-to-windows-computers'
    $list = New-Object System.Collections.Generic.List[object]
    $bad = New-Object System.Collections.Generic.List[string]
    foreach ($n in 'BITS', 'wuauserv', 'Winmgmt', 'CryptSvc') {
        $svc = Get-SctDeviceService -Name $n
        if ($null -eq $svc) { $list.Add([pscustomobject]@{ Name = $n; Status = 'Missing'; StartType = '' }); $bad.Add($n) }
        else {
            $list.Add($svc)
            if ($svc.StartType -eq 'Disabled') { $bad.Add($n) }
        }
    }
    $data = [pscustomobject]@{ Services = $list.ToArray(); Problem = $bad.ToArray() }
    if ($bad.Count -gt 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Fail -Source $src -Data $data -Summary "Missing or disabled: $($bad.ToArray() -join ', ')."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'BITS, Windows Update, WMI and Cryptographic Services are all available.'
}

function Test-SctDeviceHardwareInventory {
    <#
    .SYNOPSIS
    SCT.DEV.006. When did the client last run a hardware inventory?
    .DESCRIPTION
    READS: WMI root\ccm\invagt, class InventoryActionStatus, the row for hardware inventory
    ({00000000-0000-0000-0000-000000000001}), property LastCycleStartedDate.
    DECIDES: Skipped when no client. Warning when it never ran or is older than MaxHardwareInventoryDays. Pass otherwise.
    WHY: a client that stopped sending inventory is usually broken in a way the console does not show yet.
    .NOTES
    Repair: HardwareInventory (only when named). The 10-day default is the classic client-health tool's; the
    maintainer has not confirmed it. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/inventory/introduction-to-hardware-inventory
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.006'; $name = 'Hardware inventory ran recently'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/inventory/introduction-to-hardware-inventory'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $max = [int]$Setting['MaxHardwareInventoryDays']
    $row = @(Get-SctDeviceCim -Namespace 'root\ccm\invagt' -ClassName 'InventoryActionStatus' -Filter "InventoryActionID='{00000000-0000-0000-0000-000000000001}'")
    if ($row.Count -eq 0 -or $null -eq $row[0].LastCycleStartedDate) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data ([pscustomobject]@{ LastRun = $null; MaxDays = $max }) -Summary 'The client has no record of a hardware inventory cycle.'
    }
    $last = [datetime]$row[0].LastCycleStartedDate
    $days = [int][math]::Floor(((Get-Date) - $last).TotalDays)
    $data = [pscustomobject]@{ LastRun = $last.ToString('s'); DaysAgo = $days; MaxDays = $max }
    if ($days -gt $max) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Last hardware inventory was $days days ago (limit $max)."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "Last hardware inventory was $days days ago (limit $max)."
}

function Test-SctDeviceProvisioningMode {
    <#
    .SYNOPSIS
    SCT.DEV.007. Is the client stuck in provisioning mode?
    .DESCRIPTION
    READS: registry HKLM:\SOFTWARE\Microsoft\CCM\CcmExec, value ProvisioningMode.
    DECIDES: Skipped when no client. Fail when the value is true. Pass otherwise.
    WHY: provisioning mode is for operating system deployment; a client left in it applies no policy.
    .NOTES
    Repair: ProvisioningMode (only when named). Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/osd/understand/provision-mode
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.007'; $name = 'Client is not in provisioning mode'
    $src = 'https://learn.microsoft.com/intune/configmgr/osd/understand/provision-mode'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $value = "$(Get-SctDeviceRegistryValue -Path 'HKLM:\SOFTWARE\Microsoft\CCM\CcmExec' -Name 'ProvisioningMode')"
    $data = [pscustomobject]@{ ProvisioningMode = $value }
    if ($value -eq 'true') {
        return New-SctDeviceResult -Id $id -Name $name -Status Fail -Source $src -Data $data -Summary 'The client is in provisioning mode and applies no policy.'
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'The client is not in provisioning mode.'
}

function Test-SctDeviceClientCache {
    <#
    .SYNOPSIS
    SCT.DEV.008. How large is the client cache and where is it?
    .DESCRIPTION
    READS: WMI root\ccm\SoftMgmtAgent, class CacheConfig (Size in MB, Location).
    DECIDES: Skipped when no client. With ClientCacheSizeMB at 0: Info, a fact for planning. With it set: Pass when
    the limit equals it, Warning when it differs.
    WHY: the cache folder is disk space that comes back when the client is removed; while clients stay, a cache
    that is too small makes large deployments fail.
    .NOTES
    Repair: ClientCacheSize (only when named). Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients#BKMK_ClientCache
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.008'; $name = 'Client cache size and place'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients#BKMK_ClientCache'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $cache = @(Get-SctDeviceCim -Namespace 'root\ccm\SoftMgmtAgent' -ClassName 'CacheConfig')
    if ($cache.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary 'The client did not report its cache settings.'
    }
    $want = [int]$Setting['ClientCacheSizeMB']
    $data = [pscustomobject]@{ SizeMB = $cache[0].Size; Location = "$($cache[0].Location)"; ExpectedMB = $want }
    if ($want -gt 0 -and [int]$cache[0].Size -ne $want) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Cache limit is $($cache[0].Size) MB; $want MB is expected."
    }
    if ($want -gt 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "Cache limit is $want MB, as expected."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "Cache limit $($cache[0].Size) MB at $($cache[0].Location)."
}

function Test-SctDevicePendingRestart {
    <#
    .SYNOPSIS
    SCT.DEV.009. Is Windows waiting for a restart?
    .DESCRIPTION
    READS: whether these registry keys exist: Component Based Servicing\RebootPending and
    WindowsUpdate\Auto Update\RebootRequired.
    DECIDES: Warning when either exists. Pass otherwise.
    WHY: installs and removals, the client's included, can fail or half-finish on a device that is waiting to restart.
    .NOTES
    Pending file renames are not read: they are set by too many harmless things. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.009'; $name = 'No restart is pending'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients'
    $cbs = [bool](Test-SctDevicePath -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
    $wu = [bool](Test-SctDevicePath -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    $data = [pscustomobject]@{ ServicingRestartPending = $cbs; UpdateRestartRequired = $wu }
    if ($cbs -or $wu) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary 'Windows is waiting for a restart.'
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'No restart is pending.'
}

function Test-SctDeviceDiskSpace {
    <#
    .SYNOPSIS
    SCT.DEV.010. Does the system drive have enough free space?
    .DESCRIPTION
    READS: WMI root\cimv2, class Win32_LogicalDisk, the system drive (FreeSpace).
    DECIDES: Warning when free space is under MinFreeDiskGB. Pass otherwise.
    WHY: downloads, updates and installs fail quietly on a full drive.
    .NOTES
    The 10 GB default is the classic client-health tool's; the maintainer has not confirmed it. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/win32/cimwin32prov/win32-logicaldisk
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.010'; $name = 'System drive has enough free space'
    $src = 'https://learn.microsoft.com/windows/win32/cimwin32prov/win32-logicaldisk'
    $drive = $env:SystemDrive
    if (-not $drive) { $drive = 'C:' }
    $disk = @(Get-SctDeviceCim -Namespace 'root\cimv2' -ClassName 'Win32_LogicalDisk' -Filter "DeviceID='$drive'")
    if ($disk.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary "Drive $drive was not found."
    }
    $free = [math]::Round(([double]$disk[0].FreeSpace) / 1GB, 1)
    $min = [double]$Setting['MinFreeDiskGB']
    $data = [pscustomobject]@{ Drive = $drive; FreeGB = $free; MinimumGB = $min }
    if ($free -lt $min) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Drive $drive has $free GB free (limit $min GB)."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "Drive $drive has $free GB free (limit $min GB)."
}

function Test-SctDeviceCoManagement {
    <#
    .SYNOPSIS
    SCT.DEV.011. Is the device co-managed, and which workloads does Intune own on it?
    .DESCRIPTION
    READS: registry HKLM:\SOFTWARE\Microsoft\CCM, value CoManagementFlags.
    DECIDES: Skipped when no client. Info always: the value and the workloads it switches to Intune.
    WHY: this is the device's own view of the workload sliders; it can differ from what the site intends.
    .NOTES
    Bit meanings 2 (compliance policies), 4 (resource access) and 16 (Windows Update policies) are confirmed on
    Microsoft Learn. 8 (device configuration), 32 with 4096 (Endpoint Protection), 64 (client apps) and 128
    (Office Click-to-Run apps) are the commonly published values and are not confirmed on a Microsoft page here.
    Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/troubleshoot/mem/intune/comanage-configmgr/troubleshoot-co-management-workloads
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.011'; $name = 'Co-management state and workloads'
    $src = 'https://learn.microsoft.com/troubleshoot/mem/intune/comanage-configmgr/troubleshoot-co-management-workloads'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $raw = Get-SctDeviceRegistryValue -Path 'HKLM:\SOFTWARE\Microsoft\CCM' -Name 'CoManagementFlags'
    if ($null -eq $raw) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data ([pscustomobject]@{ Flags = $null; CoManaged = $false; Workloads = @() }) -Summary 'The client has no co-management setting: the device is not co-managed.'
    }
    $flags = [int]$raw
    # A list of pairs, not a dictionary: an ordered dictionary indexed with a number returns by position, not by key.
    $map = @(@(2, 'Compliance policies'), @(4, 'Resource access policies'), @(8, 'Device configuration'), @(16, 'Windows Update policies'), @(32, 'Endpoint Protection'), @(64, 'Client apps'), @(128, 'Office Click-to-Run apps'))
    $on = New-Object System.Collections.Generic.List[string]
    foreach ($pair in $map) { if (($flags -band $pair[0]) -eq $pair[0]) { $on.Add($pair[1]) } }
    $co = (($flags -band 1) -eq 1)
    $data = [pscustomobject]@{ Flags = $flags; CoManaged = $co; Workloads = $on.ToArray() }
    $list = 'none'
    if ($on.Count -gt 0) { $list = $on.ToArray() -join ', ' }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "Co-management value $flags. Workloads with Intune: $list."
}

function Test-SctDeviceMdmEnrollment {
    <#
    .SYNOPSIS
    SCT.DEV.012. Is the device enrolled in Intune?
    .DESCRIPTION
    READS: registry HKLM:\SOFTWARE\Microsoft\Enrollments, the keys whose ProviderID is 'MS DM Server'.
    DECIDES: Pass when one such enrollment exists. Warning when none. Investigate when more than one.
    WHY: removing the Configuration Manager client from a device that is not enrolled leaves it unmanaged.
    .NOTES
    The user name stored with the enrollment is not put in the result. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/client-management/mdm-diagnose-enrollment
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.012'; $name = 'Device is enrolled in Intune'
    $src = 'https://learn.microsoft.com/windows/client-management/mdm-diagnose-enrollment'
    $found = @(Get-SctDeviceRegistrySubKey -Path 'HKLM:\SOFTWARE\Microsoft\Enrollments' | Where-Object { $null -ne $_ -and $null -ne $_.PSObject.Properties['ProviderID'] -and $_.ProviderID -eq 'MS DM Server' })
    $data = [pscustomobject]@{ IntuneEnrollments = $found.Count }
    if ($found.Count -eq 1) { return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'The device has one Intune enrollment.' }
    if ($found.Count -eq 0) { return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary 'The device has no Intune enrollment.' }
    New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Data $data -Summary "The device has $($found.Count) Intune enrollment records; one is expected."
}

function Test-SctDeviceJoinState {
    <#
    .SYNOPSIS
    SCT.DEV.013. How is the device joined: Microsoft Entra, Active Directory, or both?
    .DESCRIPTION
    READS: output of dsregcmd.exe /status, lines AzureAdJoined and DomainJoined.
    DECIDES: Info always, worded as Microsoft Entra joined, Microsoft Entra hybrid joined, Active Directory only,
    or not joined. Investigate when the lines are not found.
    WHY: the join state decides which route off Active Directory a device can take.
    .NOTES
    Tenant name, tenant Id and device Id are in the tool's output and are deliberately NOT kept. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/entra/identity/devices/troubleshoot-device-dsregcmd
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.013'; $name = 'Join state'
    $src = 'https://learn.microsoft.com/entra/identity/devices/troubleshoot-device-dsregcmd'
    $lines = @(Invoke-SctDeviceCommand -FilePath 'dsregcmd.exe' -ArgumentList '/status')
    $entra = $null; $domain = $null
    foreach ($line in $lines) {
        if ($line -match '^\s*AzureAdJoined\s*:\s*(\w+)') { $entra = ($Matches[1] -eq 'YES') }
        if ($line -match '^\s*DomainJoined\s*:\s*(\w+)') { $domain = ($Matches[1] -eq 'YES') }
    }
    if ($null -eq $entra -or $null -eq $domain) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary 'dsregcmd did not report the join state.'
    }
    $state = 'Not joined'
    if ($entra -and $domain) { $state = 'Microsoft Entra hybrid joined' }
    elseif ($entra) { $state = 'Microsoft Entra joined' }
    elseif ($domain) { $state = 'Active Directory only' }
    $data = [pscustomobject]@{ EntraJoined = $entra; DomainJoined = $domain; State = $state }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "$state."
}

function Test-SctDeviceCloudKerberosTicket {
    <#
    .SYNOPSIS
    SCT.DEV.019. Did the signed-in user get the tickets that cloud Kerberos trust depends on?
    .DESCRIPTION
    READS: output of dsregcmd.exe /status, lines AzureAdPrt, CloudTgt and OnPremTgt (section SSO State).
    DECIDES: Info always (report only, the maintainer's decision). The summary says which of the three were
    reported as YES. When the lines are missing it says so: Windows prints the SSO State section only for a
    signed-in user, so a run as SYSTEM (Intune, Configuration Manager, Group Policy start-up) cannot see them.
    WHY: cloud Kerberos trust lets Windows Hello for Business reach on-premises file shares and applications
    without a certificate authority. The policy can be set in Intune or in Group Policy, and Group Policy wins;
    the tickets on the device are the proof that it works whichever of the two set it. The Microsoft 365 pack's
    test MP.CMMIG.3003 reads the Intune side.
    .NOTES
    Report only. Tenant name, user name and device Id in the tool's output are deliberately NOT kept.
    Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/entra/identity/authentication/kerberos#how-can-i-verify-that-my-device-has-a-partial-tgt
    https://learn.microsoft.com/windows/security/identity-protection/hello-for-business/deploy/hybrid-cloud-kerberos-trust
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.019'; $name = 'Cloud Kerberos trust tickets'
    $src = 'https://learn.microsoft.com/windows/security/identity-protection/hello-for-business/deploy/hybrid-cloud-kerberos-trust'
    $lines = @(Invoke-SctDeviceCommand -FilePath 'dsregcmd.exe' -ArgumentList '/status')
    $prt = $null; $cloud = $null; $onPrem = $null
    foreach ($line in $lines) {
        if ($line -match '^\s*AzureAdPrt\s*:\s*(\w+)') { $prt = ($Matches[1] -eq 'YES') }
        if ($line -match '^\s*CloudTgt\s*:\s*(\w+)') { $cloud = ($Matches[1] -eq 'YES') }
        if ($line -match '^\s*OnPremTgt\s*:\s*(\w+)') { $onPrem = ($Matches[1] -eq 'YES') }
    }
    $data = [pscustomobject]@{ PrimaryRefreshToken = $prt; CloudTgt = $cloud; OnPremTgt = $onPrem }
    if ($null -eq $cloud -and $null -eq $onPrem) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary 'dsregcmd did not report CloudTgt or OnPremTgt. Windows shows them only to a signed-in user; run the check in the user''s session to see them.'
    }
    $words = @()
    foreach ($pair in @(@('Primary refresh token', $prt), @('CloudTgt', $cloud), @('OnPremTgt', $onPrem))) {
        $value = 'not reported'
        if ($pair[1] -eq $true) { $value = 'YES' } elseif ($pair[1] -eq $false) { $value = 'NO' }
        $words += ('{0}: {1}' -f $pair[0], $value)
    }
    $lead = 'The user holds the cloud ticket that cloud Kerberos trust uses.'
    if ($cloud -ne $true) { $lead = 'The user holds no cloud ticket, so cloud Kerberos trust is not working for this sign-in.' }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary ($lead + ' ' + ($words -join '; ') + '.')
}

function Test-SctDeviceLastRestart {
    <#
    .SYNOPSIS
    SCT.DEV.020. How long ago did Windows last restart?
    .DESCRIPTION
    READS: WMI root\cimv2, class Win32_OperatingSystem, property LastBootUpTime.
    DECIDES: Warning when the last restart is more than MaxDaysSinceRestart days ago. Pass otherwise.
    Investigate when the time cannot be read.
    WHY: updates and client changes wait for a restart; a device that never restarts falls behind without
    showing an error. With Fast Startup, "shut down" does not count as a restart, which is why this is common.
    .NOTES
    Report only. No restart prompt is built (the classic tool has an optional one, off by default).
    The 7-day default is the classic client-health tool's; chosen by the maintainer 2026-12-08, adjustable in
    the DEFAULTS block. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/win32/cimwin32prov/win32-operatingsystem
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.020'; $name = 'Windows restarted recently'
    $src = 'https://learn.microsoft.com/windows/win32/cimwin32prov/win32-operatingsystem'
    $max = [int]$Setting['MaxDaysSinceRestart']
    $os = @(Get-SctDeviceCim -Namespace 'root\cimv2' -ClassName 'Win32_OperatingSystem')
    if ($os.Count -eq 0 -or $null -eq $os[0].LastBootUpTime) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary 'Could not run: Windows did not report when it last started.'
    }
    $last = [datetime]$os[0].LastBootUpTime
    $days = [int][math]::Floor(((Get-Date) - $last).TotalDays)
    $data = [pscustomobject]@{ LastRestart = $last.ToString('s'); DaysAgo = $days; MaxDays = $max }
    if ($days -gt $max) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Windows last restarted $days days ago (limit $max)."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "Windows last restarted $days days ago (limit $max)."
}

function Test-SctDeviceDriverProblem {
    <#
    .SYNOPSIS
    SCT.DEV.021. Does Device Manager show a device with a problem?
    .DESCRIPTION
    READS: WMI root\cimv2, class Win32_PnPEntity, rows whose ConfigManagerErrorCode is not 0.
    Code 22 (the device was disabled by a person) is left out: that is a choice, not a fault.
    DECIDES: Warning when one or more devices report a problem, with the name and code of up to ten.
    Pass when none does. Investigate when the list cannot be read.
    WHY: a missing or failed driver (network, storage, chipset) is a frequent reason a device misbehaves after
    it has been re-provisioned, and nothing in Configuration Manager or Intune reports it by default.
    .NOTES
    Report only. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/win32/cimwin32prov/win32-pnpentity
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.021'; $name = 'No device has a driver problem'
    $src = 'https://learn.microsoft.com/windows/win32/cimwin32prov/win32-pnpentity'
    $rows = @(Get-SctDeviceCim -Namespace 'root\cimv2' -ClassName 'Win32_PnPEntity' -Filter 'ConfigManagerErrorCode <> 0 AND ConfigManagerErrorCode <> 22')
    if ($rows.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Summary 'Device Manager reports no device with a problem.'
    }
    $list = @($rows | Select-Object -First 10 | ForEach-Object { [pscustomobject]@{ Name = "$($_.Name)"; ErrorCode = [int]$_.ConfigManagerErrorCode } })
    $text = @($list | ForEach-Object { '{0} (code {1})' -f $_.Name, $_.ErrorCode }) -join '; '
    $more = ''
    if ($rows.Count -gt $list.Count) { $more = " and $($rows.Count - $list.Count) more" }
    New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data ([pscustomobject]@{ Count = $rows.Count; Devices = $list }) -Summary "$($rows.Count) device(s) report a problem in Device Manager: $text$more."
}

function Test-SctDeviceClientLogSize {
    <#
    .SYNOPSIS
    SCT.DEV.022. How large may the client's log files grow?
    .DESCRIPTION
    READS: registry HKLM:\SOFTWARE\Microsoft\CCM\Logging\@Global, values LogMaxSize (bytes) and LogMaxHistory.
    DECIDES: Skipped when no client. Warning when the limit is below ClientLogSizeKB. Pass otherwise.
    Investigate when the value is missing.
    WHY: with the small default, a busy client overwrites its logs within hours, and the evidence for a fault
    is gone before anyone looks. The classic client-health tool raises the limit on every run for that reason.
    .NOTES
    Repair: ClientLogSize (only when named). The 4,096 KB default is the classic client-health tool's; chosen by
    the maintainer 2026-12-08. The registry value is counted in bytes and compared as KB x 1000, as that tool
    does; Microsoft does not document the unit. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/about-log-files
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.022'; $name = 'Client log files are large enough'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/about-log-files'
    if (-not (Test-SctDeviceClientPresent)) { return New-SctDeviceNoClientResult -Id $id -Name $name }
    $want = [int]$Setting['ClientLogSizeKB']
    $bytes = Get-SctDeviceRegistryValue -Path 'HKLM:\SOFTWARE\Microsoft\CCM\Logging\@Global' -Name 'LogMaxSize'
    $history = Get-SctDeviceRegistryValue -Path 'HKLM:\SOFTWARE\Microsoft\CCM\Logging\@Global' -Name 'LogMaxHistory'
    if ($null -eq $bytes) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary 'Could not run: the client has no log size value in the registry.'
    }
    $kb = [int][math]::Round([double]$bytes / 1000)
    $data = [pscustomobject]@{ LogMaxSizeKB = $kb; LogMaxHistory = $history; WantedKB = $want }
    if ($kb -lt $want) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Each client log is capped at $kb KB (wanted: $want KB or more), with $history older file(s) kept."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "Each client log is capped at $kb KB (wanted: $want KB or more), with $history older file(s) kept."
}

function Test-SctDeviceUpdateScanAge {
    <#
    .SYNOPSIS
    SCT.DEV.023. When did Windows last finish an update scan successfully?
    .DESCRIPTION
    READS: the Windows Update agent's own record, LastSearchSuccessDate (COM object Microsoft.Update.AutoUpdate).
    DECIDES: Warning when the last successful scan is more than MaxUpdateScanDays days ago, or when the agent
    has never scanned successfully. Pass otherwise. Investigate when the agent cannot be asked.
    WHY: a device that cannot scan gets no updates from anyone: not from the site, not from Intune, not from
    Windows Update. It is the first thing to know before moving the Windows Update workload.
    Check SCT.DEV.015 says WHERE the device scans; this one says whether scanning works at all.
    .NOTES
    Repairs (only when named, and only when this check is Warning): UpdateScanPolicyFile and
    UpdateScanPolicyFileAnyDevice. Both delete the computer's local Group Policy file, as the classic
    client-health tool does; read their help before naming either.
    The 30-day default is the classic tool's; chosen by the maintainer 2026-12-08. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/win32/api/wuapi/nf-wuapi-iautomaticupdatesresults-get_lastsearchsuccessdate
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.023'; $name = 'Windows Update scanned recently'
    $src = 'https://learn.microsoft.com/windows/win32/api/wuapi/nf-wuapi-iautomaticupdatesresults-get_lastsearchsuccessdate'
    $max = [int]$Setting['MaxUpdateScanDays']
    try { $last = Get-SctDeviceLastUpdateScan }
    catch {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Summary "Could not run: the Windows Update agent could not be asked ($($_.Exception.Message))."
    }
    if ($null -eq $last) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data ([pscustomobject]@{ LastScan = $null; MaxDays = $max }) -Summary 'The Windows Update agent has no record of a successful scan.'
    }
    $days = [int][math]::Floor(((Get-Date).ToUniversalTime() - ([datetime]$last).ToUniversalTime()).TotalDays)
    $data = [pscustomobject]@{ LastScan = ([datetime]$last).ToString('s'); DaysAgo = $days; MaxDays = $max }
    if ($days -gt $max) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "The last successful update scan was $days days ago (limit $max)."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "The last successful update scan was $days days ago (limit $max)."
}

function Test-SctDeviceCertificate {
    <#
    .SYNOPSIS
    SCT.DEV.014. Are the device's management certificates present and not about to expire?
    .DESCRIPTION
    READS: local machine certificate stores My and SMS: the Microsoft Entra device certificate (issuer contains
    MS-Organization-Access), the Intune device certificate (issuer contains Microsoft Intune MDM Device CA) and the
    Configuration Manager client's own certificates (store SMS). Subject, issuer and end date only.
    DECIDES: Fail when any of them has expired. Warning when any expires within CertificateWarningDays. Info when
    none of the three kinds is found. Pass otherwise.
    WHY: an expired device certificate silently stops sign-in to Intune or to the management point.
    .NOTES
    Thumbprints and keys are never read into the result. The 30-day default is this tool's own, not confirmed
    by the maintainer. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/network/pki-certificate-requirements
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.014'; $name = 'Management certificates are valid'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/network/pki-certificate-requirements'
    $warnDays = [int]$Setting['CertificateWarningDays']
    $now = Get-Date
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($c in @(Get-SctDeviceCertificateList -Store 'My')) {
        $kind = ''
        if ("$($c.Issuer)" -match 'MS-Organization-Access') { $kind = 'Microsoft Entra device' }
        elseif ("$($c.Issuer)" -match 'Microsoft Intune MDM Device CA') { $kind = 'Intune device' }
        if ($kind) { $list.Add([pscustomobject]@{ Kind = $kind; NotAfter = ([datetime]$c.NotAfter).ToString('s'); DaysLeft = [int][math]::Floor((([datetime]$c.NotAfter) - $now).TotalDays) }) }
    }
    foreach ($c in @(Get-SctDeviceCertificateList -Store 'SMS')) {
        $list.Add([pscustomobject]@{ Kind = 'Configuration Manager client'; NotAfter = ([datetime]$c.NotAfter).ToString('s'); DaysLeft = [int][math]::Floor((([datetime]$c.NotAfter) - $now).TotalDays) })
    }
    $all = $list.ToArray()
    $data = [pscustomobject]@{ Certificates = $all; WarningDays = $warnDays }
    if ($all.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary 'No Microsoft Entra, Intune or Configuration Manager client certificate was found.'
    }
    $expired = @($all | Where-Object { $_.DaysLeft -lt 0 })
    $soon = @($all | Where-Object { $_.DaysLeft -ge 0 -and $_.DaysLeft -le $warnDays })
    if ($expired.Count -gt 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Fail -Source $src -Data $data -Summary "Expired: $(@($expired | ForEach-Object { $_.Kind } | Select-Object -Unique) -join ', ')."
    }
    if ($soon.Count -gt 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Expiring within $warnDays days: $(@($soon | ForEach-Object { $_.Kind } | Select-Object -Unique) -join ', ')."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "$($all.Count) management certificates found, none expiring within $warnDays days."
}

function Test-SctDeviceUpdateSource {
    <#
    .SYNOPSIS
    SCT.DEV.015. Where is Windows told to look for updates?
    .DESCRIPTION
    READS: registry HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate: WUServer, AU\UseWUServer,
    AU\UseUpdateClassPolicySource and the four SetPolicyDrivenUpdateSourceFor* values.
    DECIDES: Warning when only some of the four update classes are set (Microsoft: a partial configuration is not
    supported); Warning when all four are set but the primary switch AU\UseUpdateClassPolicySource is not 1 (Windows
    then ignores them); Warning when the device is pointed at a WSUS server (UseWUServer = 1 with a server address)
    and no update class is switched to Windows Update: such a device keeps asking a server that may be going away.
    Info otherwise, with the values.
    WHY: Microsoft states that from 2503 with the hotfix rollup, and 2509, the client no longer sets or removes
    these values; whoever removes the client owns them.
    .NOTES
    The WSUS server address is in the result: keep results out of public places. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.015'; $name = 'Windows Update scan source'
    $src = 'https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies'
    $root = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    $server = "$(Get-SctDeviceRegistryValue -Path $root -Name 'WUServer')"
    $use = Get-SctDeviceRegistryValue -Path "$root\AU" -Name 'UseWUServer'
    $classPolicy = Get-SctDeviceRegistryValue -Path "$root\AU" -Name 'UseUpdateClassPolicySource'
    $classes = [ordered]@{}
    $toWu = 0
    $set = 0
    foreach ($n in 'SetPolicyDrivenUpdateSourceForFeatureUpdates', 'SetPolicyDrivenUpdateSourceForQualityUpdates', 'SetPolicyDrivenUpdateSourceForDriverUpdates', 'SetPolicyDrivenUpdateSourceForOtherUpdates') {
        $v = Get-SctDeviceRegistryValue -Path $root -Name $n
        $classes[$n] = $v
        if ($null -ne $v) { $set++ }
        if ($null -ne $v -and [int]$v -eq 0) { $toWu++ }
    }
    $data = [pscustomobject]@{ WsusServer = $server; UseWsus = $use; UseUpdateClassPolicySource = $classPolicy; UpdateClassSource = [pscustomobject]$classes; ClassesFromWindowsUpdate = $toWu; ClassesSet = $set }
    $wsus = ($null -ne $use -and [int]$use -eq 1 -and $server)
    # Microsoft: configure all four update classes or none, and the per-class values only count when the
    # primary switch AU\UseUpdateClassPolicySource is 1.
    if ($set -gt 0 -and $set -lt 4) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "Only $set of the 4 update classes have a scan source set. Windows Update does not support a partial configuration."
    }
    if ($set -eq 4 -and ($null -eq $classPolicy -or [int]$classPolicy -ne 1)) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary 'All four update classes have a scan source set, but the primary switch (AU\UseUpdateClassPolicySource) is not 1, so Windows ignores them.'
    }
    if ($wsus -and $toWu -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary 'Every update class is pointed at a WSUS server. These values stay behind when the client is removed.'
    }
    if ($wsus) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "A WSUS server is set; $toWu of 4 update classes are switched to Windows Update."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary 'No WSUS server is set by policy.'
}

function Test-SctDeviceIntuneExtension {
    <#
    .SYNOPSIS
    SCT.DEV.016. Is the Intune Management Extension installed?
    .DESCRIPTION
    READS: service IntuneManagementExtension.
    DECIDES: Info always: present and running, present and stopped, or absent.
    WHY: Win32 apps, scripts and Remediations from Intune arrive through this service; Microsoft installs it
    the first time one of those is assigned, so absence is a fact, not a fault.
    .NOTES
    Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/device-management/tools/management-extension-windows
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.016'; $name = 'Intune Management Extension'
    $src = 'https://learn.microsoft.com/intune/device-management/tools/management-extension-windows'
    $svc = Get-SctDeviceService -Name 'IntuneManagementExtension'
    if ($null -eq $svc) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data ([pscustomobject]@{ Installed = $false }) -Summary 'The Intune Management Extension is not installed.'
    }
    New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data ([pscustomobject]@{ Installed = $true; Status = $svc.Status }) -Summary "The Intune Management Extension is installed, service $($svc.Status)."
}

function Test-SctDeviceDnsRecord {
    <#
    .SYNOPSIS
    SCT.DEV.018. Does DNS point this computer's name at an address the computer really has?
    .DESCRIPTION
    READS: the computer's full DNS name; the addresses DNS returns for it; the addresses of its enabled network
    adapters (WMI root\cimv2, Win32_NetworkAdapterConfiguration).
    DECIDES: Pass when DNS returns at least one address the computer has. Warning when it returns only other
    addresses (a stale record). Investigate when the name does not resolve or no adapter address is found.
    WHY: client push, remote tools and wake-up reach a device by name; a stale DNS record sends them to another
    machine. The classic client-health tools check the same thing.
    .NOTES
    Report only. On a device that is off the corporate network or on VPN a mismatch can be normal. Addresses are
    in the result: keep results out of public places. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/plan-for-site-systems-and-clients
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.018'; $name = 'DNS points to this computer'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/plan-for-site-systems-and-clients'
    $fqdn = "$(Get-SctDeviceHostName)"
    $own = New-Object System.Collections.Generic.List[string]
    foreach ($adapter in @(Get-SctDeviceCim -Namespace 'root\cimv2' -ClassName 'Win32_NetworkAdapterConfiguration' -Filter 'IPEnabled=TRUE')) {
        foreach ($ip in @($adapter.IPAddress)) { if ($ip) { $own.Add("$ip") } }
    }
    $dns = @()
    try { $dns = @(Get-SctDeviceDnsAddress -Name $fqdn) }
    catch {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Data ([pscustomobject]@{ Name = $fqdn; DnsAddresses = @(); OwnAddresses = $own.ToArray() }) -Summary "The name $fqdn does not resolve in DNS: $($_.Exception.Message)"
    }
    $data = [pscustomobject]@{ Name = $fqdn; DnsAddresses = $dns; OwnAddresses = $own.ToArray() }
    if ($own.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Investigate -Source $src -Data $data -Summary 'No address of an enabled network adapter was found.'
    }
    $match = @($dns | Where-Object { $own.Contains("$_") })
    if ($match.Count -gt 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary "DNS returns an address of this computer for $fqdn."
    }
    New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "DNS returns $($dns -join ', ') for $fqdn; this computer has $($own.ToArray() -join ', ')."
}

function Get-SctDeviceRemnantList {
    <#
    .SYNOPSIS
    Lists which of the known client leftovers exist on this device. Internal.
    #>
    [CmdletBinding()]
    param()
    $found = New-Object System.Collections.Generic.List[object]
    foreach ($kind in 'Folders', 'Files', 'Registry') {
        foreach ($item in $script:SctDeviceRemnant[$kind]) {
            $path = [Environment]::ExpandEnvironmentVariables($item)
            if (Test-SctDevicePath -Path $path) { $found.Add([pscustomobject]@{ Kind = $kind; Path = $path }) }
        }
    }
    foreach ($store in $script:SctDeviceRemnant['Certificates']) {
        if (@(Get-SctDeviceCertificateList -Store $store).Count -gt 0) { $found.Add([pscustomobject]@{ Kind = 'Certificates'; Path = "Cert:\LocalMachine\$store" }) }
    }
    $found.ToArray()
}

function Test-SctDeviceClientRemnant {
    <#
    .SYNOPSIS
    SCT.DEV.017. What would removing the client leave behind, or what has it left behind?
    .DESCRIPTION
    READS: service CcmExec; whether these exist: folders %windir%\CCM, %windir%\ccmsetup, %windir%\ccmcache; file
    %windir%\SMSCFG.ini; registry keys HKLM:\SOFTWARE\Microsoft\CCM, CCMSetup and SMS; certificates in store SMS.
    DECIDES: Info while the client is installed (the list is what belongs to it). Without the client: Pass when
    none of them exists, Warning when some do (leftovers of an earlier removal).
    WHY: Microsoft's uninstall is one command and says nothing about what stays. A leftover SMSCFG.ini or
    certificate gives a reinstalled or re-imaged device its old identity.
    .NOTES
    Report only. The list of leftovers is general product knowledge, not a Microsoft list. The WMI namespace
    root\ccm is not looked at. Changes that act on this check: RemoveClient, RemoveClientFolders,
    RemoveClientRegistry, RemoveClientCertificates (each only when named). Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients#BKMK_UninstalClient
    #>
    [CmdletBinding()]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $id = 'SCT.DEV.017'; $name = 'Nothing is left of a removed client'
    $src = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients#BKMK_UninstalClient'
    $installed = Test-SctDeviceClientPresent
    $found = @(Get-SctDeviceRemnantList)
    $data = [pscustomobject]@{ ClientInstalled = $installed; RemnantCount = $found.Count; Remnants = $found }
    if ($installed) {
        return New-SctDeviceResult -Id $id -Name $name -Status Info -Source $src -Data $data -Summary "The client is installed. $($found.Count) of its folders, files, registry keys and certificate stores are present; the uninstall is expected to remove most of them."
    }
    if ($found.Count -eq 0) {
        return New-SctDeviceResult -Id $id -Name $name -Status Pass -Source $src -Data $data -Summary 'The client is not installed and none of its known leftovers is present.'
    }
    New-SctDeviceResult -Id $id -Name $name -Status Warning -Source $src -Data $data -Summary "The client is not installed but $($found.Count) leftover(s) remain: $(@($found | ForEach-Object { $_.Path }) -join '; ')."
}

# =====================================================================================================
# 5. Repairs. Each changes the device. None is called unless its name was given to -Repair (or baked into an
#    exported file by someone who named it at export). Every one honours -WhatIf.
# =====================================================================================================
function Repair-SctDeviceClientService {
    <#
    .SYNOPSIS
    Repair ClientService: sets the SMS Agent Host service to Automatic and starts it.
    .DESCRIPTION
    CHANGES: start type of service CcmExec; starts the service. Belongs to check SCT.DEV.002.
    .NOTES
    Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    if ($PSCmdlet.ShouldProcess('service CcmExec', 'Set start type to Automatic and start')) {
        Set-SctDeviceServiceState -Name 'CcmExec' -StartupType 'Automatic' -Start
        'Service set to Automatic and started.'
    }
}

function Repair-SctDeviceWmiRepository {
    <#
    .SYNOPSIS
    Repair WmiRepository: runs winmgmt /salvagerepository.
    .DESCRIPTION
    CHANGES: Windows rebuilds its WMI repository, keeping what it can read. Belongs to check SCT.DEV.003.
    .NOTES
    The heaviest repair here. Microsoft documents the switch; whether to use it on a given device is a judgement
    for the person who names it. Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/windows/win32/wmisdk/winmgmt
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param()
    if ($PSCmdlet.ShouldProcess('WMI repository', 'winmgmt /salvagerepository')) {
        (@(Invoke-SctDeviceCommand -FilePath 'winmgmt.exe' -ArgumentList '/salvagerepository') -join ' ').Trim()
    }
}

function Repair-SctDeviceDependentService {
    <#
    .SYNOPSIS
    Repair DependentService: takes BITS, Windows Update, WMI and Cryptographic Services out of the Disabled state.
    .DESCRIPTION
    CHANGES: start type only, and only for a service that is Disabled: BITS and wuauserv to Manual, Winmgmt and
    CryptSvc to Automatic (the Windows defaults). Belongs to check SCT.DEV.005.
    .NOTES
    A missing service is not something this repair can fix. Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    $want = [ordered]@{ BITS = 'Manual'; wuauserv = 'Manual'; Winmgmt = 'Automatic'; CryptSvc = 'Automatic' }
    $done = New-Object System.Collections.Generic.List[string]
    foreach ($n in $want.Keys) {
        $svc = Get-SctDeviceService -Name $n
        if ($null -ne $svc -and $svc.StartType -eq 'Disabled') {
            if ($PSCmdlet.ShouldProcess("service $n", "Set start type to $($want[$n])")) {
                Set-SctDeviceServiceState -Name $n -StartupType $want[$n]
                $done.Add("$n to $($want[$n])")
            }
        }
    }
    if ($done.Count -gt 0) { "Changed: $($done.ToArray() -join ', ')." }
}

function Repair-SctDeviceHardwareInventory {
    <#
    .SYNOPSIS
    Repair HardwareInventory: asks the client to run a hardware inventory cycle now.
    .DESCRIPTION
    CHANGES: nothing is configured; the client is told to start the cycle. Belongs to check SCT.DEV.006.
    .NOTES
    Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    if ($PSCmdlet.ShouldProcess('Configuration Manager client', 'Start a hardware inventory cycle')) {
        Invoke-SctDeviceClientMethod -MethodName 'TriggerSchedule' -Arguments @{ sScheduleID = '{00000000-0000-0000-0000-000000000001}' } | Out-Null
        'Hardware inventory cycle requested.'
    }
}

function Repair-SctDeviceProvisioningMode {
    <#
    .SYNOPSIS
    Repair ProvisioningMode: takes the client out of provisioning mode.
    .DESCRIPTION
    CHANGES: calls the client's SetClientProvisioningMode method with false. Belongs to check SCT.DEV.007.
    .NOTES
    Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()
    if ($PSCmdlet.ShouldProcess('Configuration Manager client', 'Leave provisioning mode')) {
        Invoke-SctDeviceClientMethod -MethodName 'SetClientProvisioningMode' -Arguments @{ bEnable = $false } | Out-Null
        'Client taken out of provisioning mode.'
    }
}

function Repair-SctDeviceClientCacheSize {
    <#
    .SYNOPSIS
    Repair ClientCacheSize: sets the client cache limit to the setting ClientCacheSizeMB.
    .DESCRIPTION
    CHANGES: the Size of the client's CacheConfig. Belongs to check SCT.DEV.008. Does nothing when
    ClientCacheSizeMB is 0.
    .NOTES
    The client reads the new limit when its service next starts; this repair does not restart the service.
    Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $want = [int]$Setting['ClientCacheSizeMB']
    if ($want -le 0) { return 'ClientCacheSizeMB is not set; nothing to change.' }
    if ($PSCmdlet.ShouldProcess('Configuration Manager client cache', "Set the limit to $want MB")) {
        Set-SctDeviceCacheSize -SizeMB $want
        "Cache limit set to $want MB; it applies when the client service next starts."
    }
}

function Repair-SctDeviceClientLogSize {
    <#
    .SYNOPSIS
    Repair ClientLogSize: sets the size limit of the client's log files to the setting ClientLogSizeKB.
    .DESCRIPTION
    CHANGES: registry HKLM:\SOFTWARE\Microsoft\CCM\Logging\@Global, value LogMaxSize. Belongs to check
    SCT.DEV.022. The number of older log files kept (LogMaxHistory) is left as it is.
    .NOTES
    The client reads the limit when its service next starts; this repair does not restart the service.
    The classic client-health tool also calls the client's own method for this; that call is not built.
    Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $want = [int]$Setting['ClientLogSizeKB']
    if ($want -le 0) { return 'ClientLogSizeKB is not set; nothing to change.' }
    if ($PSCmdlet.ShouldProcess('Configuration Manager client log files', "Set the size limit to $want KB")) {
        Set-SctDeviceClientLogSize -Bytes ($want * 1000)
        "Client log size limit set to $want KB; it applies when the client service next starts."
    }
}

function Reset-SctDevicePolicyFile {
    <#
    .SYNOPSIS
    The shared part of the two update-scan repairs: delete the local Group Policy file and run gpupdate.
    .DESCRIPTION
    The file is %windir%\System32\GroupPolicy\Machine\registry.pol. Windows writes the computer's Group Policy
    registry settings into it; when it is damaged, policy stops applying and Windows Update scans can fail.
    Group Policy writes the file again at the next refresh, from the domain's policies. Settings that were made
    in LOCAL Group Policy on this one computer are in the same file and do not come back.
    .PARAMETER KeepCopy
    Copy the file to registry.pol.SccmToolkit-<date and time> in the same folder before deleting it.
    #>
    [CmdletBinding()]
    param([switch] $KeepCopy)
    $windows = $env:windir
    if (-not $windows) { $windows = 'C:\Windows' }
    $file = $windows + '\System32\GroupPolicy\Machine\registry.pol'
    if (-not (Test-SctDevicePath -Path $file)) { return 'There is no local Group Policy file (registry.pol); nothing to delete.' }
    $kept = ''
    if ($KeepCopy) {
        $copy = $file + '.SccmToolkit-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
        Copy-SctDeviceItem -Path $file -Destination $copy
        $kept = " A copy was kept as $copy."
    }
    Remove-SctDeviceItem -Path $file
    $exit = Start-SctDeviceProcess -FilePath 'gpupdate.exe' -ArgumentList @('/force', '/wait:120')
    "Deleted registry.pol and ran gpupdate /force (exit code $exit).$kept Run the check again after the next update scan."
}

function Repair-SctDeviceUpdateScanPolicyFile {
    <#
    .SYNOPSIS
    Repair UpdateScanPolicyFile: on a DOMAIN-JOINED device, keeps a copy of the local Group Policy file, deletes
    it and runs gpupdate /force.
    .DESCRIPTION
    CHANGES: deletes %windir%\System32\GroupPolicy\Machine\registry.pol after copying it next to itself.
    Belongs to check SCT.DEV.023 and runs only when that check is Warning (or with -Force).
    REFUSES on a device that is not joined to an Active Directory domain: there, nothing rebuilds the file, so
    every locally set policy in it would be lost for no gain.
    WHY THIS WORKS when it works: a damaged registry.pol is a known cause of failed update scans; the classic
    client-health tool makes the same repair. It is NOT a general cure for a device that does not scan.
    .NOTES
    The maintainer chose to have both this guarded form and the classic form (2026-12-08).
    Not yet run on a real device.
    .LINK
    https://learn.microsoft.com/troubleshoot/windows-client/group-policy/applying-group-policy-troubleshooting-guidance
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $computer = @(Get-SctDeviceCim -Namespace 'root\cimv2' -ClassName 'Win32_ComputerSystem')
    if ($computer.Count -eq 0 -or $computer[0].PartOfDomain -ne $true) {
        return 'Refused: this device is not joined to an Active Directory domain, so nothing would rebuild the local Group Policy file.'
    }
    if ($PSCmdlet.ShouldProcess('local Group Policy file (registry.pol)', 'Keep a copy, delete the file and run gpupdate /force')) {
        Reset-SctDevicePolicyFile -KeepCopy
    }
}

function Repair-SctDeviceUpdateScanPolicyFileAnyDevice {
    <#
    .SYNOPSIS
    Repair UpdateScanPolicyFileAnyDevice: deletes the local Group Policy file on ANY device, keeps no copy, and
    runs gpupdate /force. This is what the classic client-health tool does.
    .DESCRIPTION
    CHANGES: deletes %windir%\System32\GroupPolicy\Machine\registry.pol. Nothing is kept.
    Belongs to check SCT.DEV.023 and runs only when that check is Warning (or with -Force).
    ON A DEVICE WITH NO DOMAIN (Microsoft Entra joined or workgroup) nothing rebuilds the file: policies that were
    set in local Group Policy on that computer are gone. Settings delivered by Intune are not in this file and
    are not affected. Prefer UpdateScanPolicyFile unless you know why you need this one.
    .NOTES
    The maintainer chose to have both forms (2026-12-08). Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    if ($PSCmdlet.ShouldProcess('local Group Policy file (registry.pol)', 'Delete the file, keeping no copy, and run gpupdate /force')) {
        Reset-SctDevicePolicyFile
    }
}

function Update-SctDeviceComplianceState {
    <#
    .SYNOPSIS
    Change RefreshComplianceState: asks the client to send its full software update compliance state again.
    .DESCRIPTION
    CHANGES: nothing is configured; the client resends its update compliance to the site. Does nothing when the
    client is not installed. The classic client-health tools do this on a schedule; here it runs only when named.
    .NOTES
    Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    if (-not (Test-SctDeviceClientPresent)) { return 'The client is not installed; nothing to refresh.' }
    if ($PSCmdlet.ShouldProcess('Configuration Manager client', 'Resend software update compliance state')) {
        Invoke-SctDeviceComplianceRefresh
        'Compliance state refresh requested.'
    }
}

function Install-SctDeviceClient {
    <#
    .SYNOPSIS
    Change ReinstallClient: installs or reinstalls the Configuration Manager client with ccmsetup.exe.
    .DESCRIPTION
    ACTS WHEN one of these is true (otherwise it says so and does nothing):
      - the client is not installed (service CcmExec does not exist);
      - the client service exists but is not running (try the repair ClientService first: it is lighter);
      - MinimumClientVersion is set and the installed client is below it.
    CHANGES: runs ccmsetup.exe with the install properties from the settings, then waits (InstallTimeoutMinutes)
    for the service CcmExec to exist and run.
    WHERE ccmsetup.exe COMES FROM: setting ClientSetupPath (a folder or the full path; the site's Client share is
    the usual place). When that is empty, %windir%\ccmsetup\ccmsetup.exe if an earlier install left it. When
    neither exists the step refuses. Setting ClientManagementPoint adds /mp:<name>, which makes ccmsetup download
    the client files from that management point.
    .NOTES
    For devices that only reach the internet, Microsoft's route is not this step: deploy ccmsetup.msi from Intune
    with a CCMSETUPCMD line, or use the cloud management gateway. On a project moving away from Configuration
    Manager, use this only while devices are meant to stay co-managed. Cannot be named together with RemoveClient.
    Not yet run on a real device; how ccmsetup.exe reports back is not confirmed (it hands the install to a service
    and returns early), which is why this step watches the client service instead of the exit code.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    $svc = Get-SctDeviceService -Name 'CcmExec'
    $reason = ''
    if ($null -eq $svc) { $reason = 'the client is not installed' }
    elseif ($svc.Status -ne 'Running') { $reason = "the client service is $($svc.Status)" }
    else {
        $min = "$($Setting['MinimumClientVersion'])"
        if ($min) {
            $client = @(Get-SctDeviceCim -Namespace 'root\ccm' -ClassName 'SMS_Client')
            $version = ''
            if ($client.Count -gt 0) { $version = "$($client[0].ClientVersion)" }
            if (-not $version) { $reason = 'the client reports no version' }
            elseif ([version]$version -lt [version]$min) { $reason = "client version $version is below $min" }
        }
    }
    if (-not $reason) { return 'The client is installed, running and not below the minimum version; nothing to reinstall.' }
    $setup = ''
    $given = "$($Setting['ClientSetupPath'])"
    if ($given) {
        if ($given -match '(?i)ccmsetup\.exe$') { $setup = $given } else { $setup = Join-Path $given 'ccmsetup.exe' }
    }
    else { $setup = [Environment]::ExpandEnvironmentVariables('%windir%\ccmsetup\ccmsetup.exe') }
    if (-not (Test-SctDevicePath -Path $setup)) { throw "ccmsetup.exe was not found at $setup. Set ClientSetupPath at the top of the script (or in a settings file) to the site's Client folder." }
    $arguments = New-Object System.Collections.Generic.List[string]
    $mp = "$($Setting['ClientManagementPoint'])"
    $properties = @($Setting['ClientInstallProperty'] | Where-Object { $_ })
    if ($mp -and @($properties | Where-Object { $_ -match '(?i)^/mp:' }).Count -eq 0) { $arguments.Add("/mp:$mp") }
    foreach ($p in $properties) { $arguments.Add("$p") }
    if ($PSCmdlet.ShouldProcess('Configuration Manager client', "ccmsetup.exe $($arguments.ToArray() -join ' ') (because $reason)")) {
        $code = Start-SctDeviceProcess -FilePath $setup -ArgumentList $arguments.ToArray()
        $tries = [int]([math]::Max(1, [int]$Setting['InstallTimeoutMinutes'] * 6))
        for ($i = 0; $i -lt $tries; $i++) {
            $now = Get-SctDeviceService -Name 'CcmExec'
            if ($null -ne $now -and $now.Status -eq 'Running') { return "Reinstalled because $reason (ccmsetup exit code $code); the client service is running." }
            Wait-SctDevice -Seconds 10
        }
        throw "ccmsetup.exe was started because $reason (exit code $code) but the client service is not running after $($Setting['InstallTimeoutMinutes']) minutes. See %windir%\ccmsetup\logs\ccmsetup.log."
    }
}

function Remove-SctDeviceClient {
    <#
    .SYNOPSIS
    Change RemoveClient: runs Microsoft's supported uninstall of the Configuration Manager client and verifies it.
    .DESCRIPTION
    CHANGES: runs %windir%\ccmsetup\ccmsetup.exe /uninstall, then waits (setting RemovalTimeoutMinutes) until the
    service CcmExec no longer exists. It deletes nothing itself: what the uninstall leaves is reported by check
    SCT.DEV.017 after this step and removed only by the separately named clean-up steps.
    Does nothing when the client is not installed. Throws when ccmsetup.exe is missing or the service is still
    there after the wait.
    .NOTES
    The only removal Microsoft documents. On a co-managed device the site can reinstall the client (automatic
    client push, software update-based installation): see site checks SCT.CLIENT.001 and SCT.CLIENT.004 first.
    Not yet run on a real device; how long ccmsetup.exe itself keeps running is not confirmed.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients#BKMK_UninstalClient
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    if (-not (Test-SctDeviceClientPresent)) { return 'The client is not installed; nothing to remove.' }
    $setup = [Environment]::ExpandEnvironmentVariables('%windir%\ccmsetup\ccmsetup.exe')
    if (-not (Test-SctDevicePath -Path $setup)) { throw "ccmsetup.exe was not found at $setup, so the supported uninstall cannot run." }
    if ($PSCmdlet.ShouldProcess('Configuration Manager client', 'ccmsetup.exe /uninstall')) {
        $code = Start-SctDeviceProcess -FilePath $setup -ArgumentList '/uninstall'
        $tries = [int]([math]::Max(1, [int]$Setting['RemovalTimeoutMinutes'] * 6))
        for ($i = 0; $i -lt $tries; $i++) {
            if (-not (Test-SctDeviceClientPresent)) { return "Uninstall finished (exit code $code); the client service is gone." }
            Wait-SctDevice -Seconds 10
        }
        throw "ccmsetup.exe /uninstall returned exit code $code but the client service is still present after $($Setting['RemovalTimeoutMinutes']) minutes. See %windir%\ccmsetup\logs\ccmsetup.log."
    }
}

function Remove-SctDeviceClientPart {
    <#
    .SYNOPSIS
    Shared body of the three clean-up steps. Internal.
    .DESCRIPTION
    Refuses while the client is installed: deleting its folders, keys or certificates from under a running client
    breaks it without removing it.
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([Parameter(Mandatory = $true)][string[]] $Kind)
    if (Test-SctDeviceClientPresent) { throw 'The client is still installed. Run RemoveClient first; clean-up steps only act on leftovers.' }
    $done = New-Object System.Collections.Generic.List[string]
    foreach ($item in @(Get-SctDeviceRemnantList | Where-Object { $Kind -contains $_.Kind })) {
        if ($PSCmdlet.ShouldProcess($item.Path, 'Delete')) {
            if ($item.Kind -eq 'Certificates') { Remove-SctDeviceItem -Path $item.Path -ChildrenOnly } else { Remove-SctDeviceItem -Path $item.Path }
            $done.Add($item.Path)
        }
    }
    if ($done.Count -gt 0) { "Deleted: $($done.ToArray() -join '; ')." }
    elseif (-not $WhatIfPreference) { 'Nothing of this kind was left.' }
}

function Remove-SctDeviceClientFolder {
    <#
    .SYNOPSIS
    Change RemoveClientFolders: deletes leftover client folders (%windir%\CCM, ccmsetup, ccmcache) and SMSCFG.ini.
    .NOTES
    Not documented by Microsoft. Refused while the client is installed. Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    Remove-SctDeviceClientPart -Kind 'Folders', 'Files'
}

function Remove-SctDeviceClientRegistry {
    <#
    .SYNOPSIS
    Change RemoveClientRegistry: deletes leftover registry keys HKLM:\SOFTWARE\Microsoft\CCM, CCMSetup and SMS.
    .NOTES
    Not documented by Microsoft. Refused while the client is installed. Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    Remove-SctDeviceClientPart -Kind 'Registry'
}

function Remove-SctDeviceClientCertificate {
    <#
    .SYNOPSIS
    Change RemoveClientCertificates: deletes the client's own certificates from the local machine store SMS.
    .NOTES
    Not documented by Microsoft. Refused while the client is installed. Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param([hashtable] $Setting = (Get-SctDeviceSetting))
    Remove-SctDeviceClientPart -Kind 'Certificates'
}

# =====================================================================================================
# 6. Run and export
# =====================================================================================================
function Get-SctDeviceCheck {
    <#
    .SYNOPSIS
    Lists the device checks: Id, command, area and the repair that belongs to each (if any).
    .EXAMPLE
    Get-SctDeviceCheck | Format-Table
    #>
    [CmdletBinding()]
    param()
    foreach ($c in $script:SctDeviceCheckTable) {
        $r = @($script:SctDeviceRepairTable | Where-Object { $_.CheckId -eq $c.Id })
        $repair = ''
        if ($r.Count -gt 0) { $repair = (@($r | ForEach-Object { $_.Name }) -join ', ') }
        [pscustomobject]@{ Id = $c.Id; Command = $c.Command; Area = $c.Area; Priority = $c.Priority; Repair = $repair }
    }
}

function Get-SctDeviceRepair {
    <#
    .SYNOPSIS
    Lists the repairs that exist: name, the check each belongs to, and what it changes.
    .EXAMPLE
    Get-SctDeviceRepair | Format-Table -Wrap
    #>
    [CmdletBinding()]
    param()
    foreach ($r in $script:SctDeviceRepairTable) { [pscustomobject]@{ Name = $r.Name; Kind = $r.Kind; CheckId = $r.CheckId; Does = $r.Does } }
}

function Get-SctDeviceSummaryLine {
    <#
    .SYNOPSIS
    One line that sums up a run, short enough for Intune (which keeps 2,048 characters of output).
    .PARAMETER Result
    Rows from Invoke-SctDeviceCheck.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]] $Result)
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($s in 'Fail', 'Warning', 'Investigate', 'Pass', 'Info', 'Skipped') {
        $n = @($Result | Where-Object { $_.Status -eq $s }).Count
        if ($n -gt 0) { $parts.Add("$s=$n") }
    }
    $bad = @($Result | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Warning' } | ForEach-Object { "$($_.Id) $($_.Status)" })
    $line = "SccmToolkit device $($script:SctDeviceVersion): $($parts.ToArray() -join ' ')"
    if ($bad.Count -gt 0) { $line = "$line | $($bad -join '; ')" }
    if ($line.Length -gt 2000) { $line = $line.Substring(0, 2000) }
    $line
}

function Write-SctDeviceLog {
    <#
    .SYNOPSIS
    Adds a line to device.log in the local results folder. Never stops a run when the log cannot be written.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Folder, [Parameter(Mandatory = $true)][string] $Message)
    try {
        if (-not (Test-Path -LiteralPath $Folder)) { New-Item -ItemType Directory -Path $Folder -Force -WhatIf:$false -Confirm:$false | Out-Null }
        Add-Content -LiteralPath (Join-Path $Folder 'device.log') -Value "$((Get-Date).ToString('s')) $Message" -WhatIf:$false -Confirm:$false
    }
    catch { Write-Verbose "Log not written: $($_.Exception.Message)" }
}

function Invoke-SctDeviceCheck {
    <#
    .SYNOPSIS
    Runs the device checks on this computer, saves the results, and runs ONLY the repairs named with -Repair.
    .DESCRIPTION
    With no repair named, this command changes nothing on the device except its own results folder. A repair is
    named with -Repair, or in the Repair line of the DEFAULTS block at the top of the script; the two lists are added
    together.

    A repair runs when both are true: its name is in -Repair, and its check reported Fail or Warning. After a
    repair the check is run again and the new row replaces the old one. -WhatIf shows what each named repair
    would do and changes nothing.

    -Force removes the second condition: every repair named in -Repair runs, whether or not its check reported a
    problem. -Force alone, with no -Repair, runs nothing: a repair still has to be named.

    Results: results.json and device.log in the local folder (setting LocalPath). When setting ResultShare is
    filled the results file is also copied there as <computer name>.json. When setting ResultUri is filled the
    same JSON is posted to that https address. Both are off until filled in; a failure to copy or post is logged
    and never fails the run.
    .PARAMETER Repair
    Names of repairs to allow, from Get-SctDeviceRepair. Default: none.
    .PARAMETER Force
    Run every named repair even when its check did not report a problem. Does nothing without -Repair.
    .PARAMETER NoSave
    Do not write results.json, the log, the share copy or the web post.
    .EXAMPLE
    Invoke-SctDeviceCheck | Format-Table Id, Status, Summary -Wrap
    .EXAMPLE
    Invoke-SctDeviceCheck -Repair ClientService, ProvisioningMode -WhatIf
    .EXAMPLE
    Invoke-SctDeviceCheck -Repair HardwareInventory -Force
    .NOTES
    Run elevated: several reads and every repair need administrator rights. Not yet run on a real device.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([string[]] $Repair = @(), [switch] $Force, [switch] $NoSave)
    $known = @($script:SctDeviceRepairTable | ForEach-Object { $_.Name })
    foreach ($r in $Repair) { if ($known -notcontains $r) { throw "Unknown repair '$r'. Known repairs: $($known -join ', ')." } }
    $setting = Get-SctDeviceSetting
    # Repairs listed in the DEFAULTS block at the top of the script count as named, the same as -Repair.
    foreach ($r in @($setting['Repair'])) {
        if ($known -notcontains $r) { throw "Unknown repair '$r' in the Repair line at the top of the script. Known repairs: $($known -join ', ')." }
        if ($Repair -notcontains $r) { $Repair += $r }
    }
    if ($Repair -contains 'ReinstallClient' -and @($Repair | Where-Object { $_ -like 'RemoveClient*' }).Count -gt 0) { throw 'ReinstallClient cannot be named together with RemoveClient or its clean-up steps.' }
    $folder = $setting['LocalPath']
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($check in $script:SctDeviceCheckTable) {
        if (@($setting['SkipCheck']) -contains $check.Id) { continue }
        try { $rows.Add((& $check.Command -Setting $setting)) }
        catch { $rows.Add((New-SctDeviceResult -Id $check.Id -Name $check.Command -Status Investigate -Summary "The check could not run: $($_.Exception.Message)")) }
    }
    $repairLog = New-Object System.Collections.Generic.List[object]
    foreach ($name in $Repair) {
        $def = @($script:SctDeviceRepairTable | Where-Object { $_.Name -eq $name })[0]
        $index = -1
        for ($i = 0; $i -lt $rows.Count; $i++) { if ($rows[$i].Id -eq $def.CheckId) { $index = $i } }
        $entry = [ordered]@{ Name = $name; CheckId = $def.CheckId; Outcome = ''; Message = ''; At = (Get-Date).ToString('s') }
        $needed = ($index -ge 0 -and ($rows[$index].Status -eq 'Fail' -or $rows[$index].Status -eq 'Warning'))
        # A change (removal) is not gated on Fail or Warning: "the client is installed" is a fact, not a fault.
        # The step itself decides whether it applies, and says so.
        if ($def.Kind -eq 'Change') { $needed = $true }
        $entry['Kind'] = $def.Kind
        $entry['Forced'] = ([bool]$Force -and -not $needed)
        if (-not $needed -and -not $Force) {
            $entry.Outcome = 'NotNeeded'; $entry.Message = 'Its check did not report a problem.'
        }
        else {
            try {
                $takesSetting = (Get-Command $def.Command).Parameters.ContainsKey('Setting')
                if ($takesSetting) { $out = @(& $def.Command -Setting $setting) } else { $out = @(& $def.Command) }
                if ($WhatIfPreference) { $entry.Outcome = 'WhatIf'; $entry.Message = $def.Does }
                elseif ($out.Count -eq 0) { $entry.Outcome = 'Declined'; $entry.Message = 'Nothing was changed.' }
                else {
                    $entry.Outcome = 'Ran'; $entry.Message = ($out -join ' ')
                    $check = @($script:SctDeviceCheckTable | Where-Object { $_.Id -eq $def.CheckId })[0]
                    if ($index -ge 0) { try { $rows[$index] = (& $check.Command -Setting $setting) } catch { Write-Verbose "Re-check failed: $($_.Exception.Message)" } }
                }
            }
            catch { $entry.Outcome = 'Failed'; $entry.Message = $_.Exception.Message }
        }
        $repairLog.Add([pscustomobject]$entry)
    }
    $result = $rows.ToArray()
    if (-not $NoSave) {
        $doc = [pscustomobject]@{
            Tool         = 'SccmToolkit.Device'
            Version      = $script:SctDeviceVersion
            ComputerName = $env:COMPUTERNAME
            RanAt        = (Get-Date).ToString('s')
            Results      = $result
            Repairs      = $repairLog.ToArray()
        }
        $json = $doc | ConvertTo-Json -Depth 6
        try {
            if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force -WhatIf:$false -Confirm:$false | Out-Null }
            [IO.File]::WriteAllText((Join-Path $folder 'results.json'), $json, (New-Object System.Text.UTF8Encoding($false)))
        }
        catch { Write-Warning "Results not saved to ${folder}: $($_.Exception.Message)" }
        Write-SctDeviceLog -Folder $folder -Message (Get-SctDeviceSummaryLine -Result $result)
        foreach ($e in $repairLog) { Write-SctDeviceLog -Folder $folder -Message "Repair $($e.Name): $($e.Outcome). $($e.Message)" }
        if ($setting['ResultShare']) {
            try { Copy-Item -LiteralPath (Join-Path $folder 'results.json') -Destination (Join-Path $setting['ResultShare'] "$($env:COMPUTERNAME).json") -Force -ErrorAction Stop -WhatIf:$false -Confirm:$false }
            catch { Write-SctDeviceLog -Folder $folder -Message "Share copy failed: $($_.Exception.Message)" }
        }
        if ($setting['ResultUri']) {
            if ("$($setting['ResultUri'])" -notmatch '^https://') { Write-SctDeviceLog -Folder $folder -Message 'Web post skipped: the address must start with https://' }
            else {
                try { Send-SctDeviceWebRequest -Uri $setting['ResultUri'] -Body $json }
                catch { Write-SctDeviceLog -Folder $folder -Message "Web post failed: $($_.Exception.Message)" }
            }
        }
    }
    foreach ($e in $repairLog) { Write-Verbose "Repair $($e.Name): $($e.Outcome). $($e.Message)" }
    $result
}

function Export-SctDeviceScript {
    <#
    .SYNOPSIS
    Writes ready-to-deploy files for one delivery route, holding ONLY the repairs you name.
    .DESCRIPTION
    The files are self-contained copies of this module with a short ending that runs the checks. Repairs named
    with -Repair are written into the file; a file exported without -Repair can only check. The limits and paths in
    the files are the ones in the DEFAULTS block of this module at the moment of export: set them there first.

    Targets:
      IntuneRemediation   Detect-SccmToolkitDevice.ps1 and, when repairs are named, Remediate-SccmToolkitDevice.ps1.
                          Detect exits 1 when a check that has a named repair reports Fail or Warning (with no
                          repairs named: when any check reports Fail). Intune then runs the repair file.
      ConfigMgrRunScript  SccmToolkit-Device.ps1 to import under Software Library > Scripts and approve.
      IntuneWin32         A folder with SccmToolkit-Device.ps1, Install.cmd and a README with the install command
      ConfigMgrPackage    and a detection rule. Wrapping the folder into .intunewin is done with Microsoft's tool.
      GroupPolicy         SccmToolkit-Device.ps1 and a README for a startup script or scheduled task.

    When -Target is left out the command asks which route the files are for.
    .PARAMETER Target
    IntuneRemediation, IntuneWin32, ConfigMgrRunScript, ConfigMgrPackage or GroupPolicy.
    .PARAMETER Repair
    Repairs to write into the files, from Get-SctDeviceRepair. Default: none.
    .PARAMETER Force
    Write the named repairs so that they run on every device the file reaches, not only where the check found the
    problem. For IntuneRemediation the detect file then always exits 1, so Intune always runs the repair file.
    .PARAMETER OutputPath
    Folder to write to. A subfolder named after the target is created in it.
    .EXAMPLE
    Export-SctDeviceScript -Target IntuneRemediation -Repair ClientService -OutputPath .\out
    .NOTES
    Intune facts used: a repair file runs only when the detect file exits 1; output is kept to 2,048 characters;
    files must be UTF-8 (written here without a byte order mark). Not yet uploaded to Intune or Configuration Manager.
    .LINK
    https://learn.microsoft.com/intune/device-management/tools/deploy-remediations
    .LINK
    https://learn.microsoft.com/intune/configmgr/apps/deploy-use/create-deploy-scripts
    #>
    [CmdletBinding()]
    param(
        [string] $Target,
        [string[]] $Repair = @(),
        [switch] $Force,
        [Parameter(Mandatory = $true)][string] $OutputPath
    )
    $targets = @($script:SctDeviceTargetTable | ForEach-Object { $_.Name })
    if (-not $Target) {
        $i = 0
        $menu = foreach ($t in $script:SctDeviceTargetTable) { $i++; "  $i. $($t.Text)" }
        $answer = "$(Read-SctDeviceChoice -Prompt ("Where will this be used?`n" + ($menu -join "`n") + "`nType the number"))".Trim()
        $n = 0
        if ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $targets.Count) { $Target = $targets[$n - 1] }
        else { throw "'$answer' is not one of 1 to $($targets.Count)." }
    }
    if ($targets -notcontains $Target) { throw "Unknown target '$Target'. Known targets: $($targets -join ', ')." }
    $known = @($script:SctDeviceRepairTable | ForEach-Object { $_.Name })
    foreach ($r in $Repair) { if ($known -notcontains $r) { throw "Unknown repair '$r'. Known repairs: $($known -join ', ')." } }

    $source = $script:SctDeviceSourcePath
    if (-not $source -or -not (Test-Path -LiteralPath $source)) { throw 'The module file was not found, so a self-contained copy cannot be written. Run this command from the imported module.' }
    $body = Get-Content -LiteralPath $source -Raw
    $cut = $body.LastIndexOf('# ===== MODULE ENDING')
    if ($cut -gt 0) { $body = $body.Substring(0, $cut) }
    $repairList = "@($(@($Repair | ForEach-Object { "'$_'" }) -join ', '))"
    $checkIds = @($script:SctDeviceRepairTable | Where-Object { $Repair -contains $_.Name -and $_.Kind -eq 'Repair' } | ForEach-Object { "'$($_.CheckId)'" })
    $wantsRemoval = ($Repair -contains 'RemoveClient')
    $wantsCleanup = (@($Repair | Where-Object { $_ -like 'RemoveClient?*' }).Count -gt 0)
    $wantsReinstall = ($Repair -contains 'ReinstallClient')
    if ($Force -and $Repair.Count -eq 0) { throw '-Force needs at least one repair named with -Repair.' }
    if ($Repair -contains 'ReinstallClient' -and @($Repair | Where-Object { $_ -like 'RemoveClient*' }).Count -gt 0) { throw 'ReinstallClient cannot be named together with RemoveClient or its clean-up steps.' }
    $forceText = ''
    if ($Force) { $forceText = ' -Force' }
    $stamp = "# Written by Export-SctDeviceScript $($script:SctDeviceVersion) for $Target. Repairs in this file: $(if ($Repair.Count) { $Repair -join ', ' } else { 'none' })$(if ($Force) { ' (forced: run on every device)' }).`r`n"

    $detect = @"
`$rows = @(Invoke-SctDeviceCheck)
Write-Output (Get-SctDeviceSummaryLine -Result `$rows)
`$ids = @($($checkIds -join ', '))
`$named = $($Repair.Count)
if (`$named -gt 0) { `$bad = @(`$rows | Where-Object { `$ids -contains `$_.Id -and (`$_.Status -eq 'Fail' -or `$_.Status -eq 'Warning') }) }
else { `$bad = @(`$rows | Where-Object { `$_.Status -eq 'Fail' }) }
`$left = @(`$rows | Where-Object { `$_.Id -eq 'SCT.DEV.017' })
if (`$left.Count -gt 0 -and `$null -ne `$left[0].Data) {
    if (`$$wantsRemoval -and `$left[0].Data.ClientInstalled) { `$bad += `$left[0] }
    if (`$$wantsCleanup -and -not `$left[0].Data.ClientInstalled -and `$left[0].Data.RemnantCount -gt 0) { `$bad += `$left[0] }
    if (`$$wantsReinstall -and -not `$left[0].Data.ClientInstalled) { `$bad += `$left[0] }
}
if (`$$wantsReinstall) { `$bad += @(`$rows | Where-Object { (`$_.Id -eq 'SCT.DEV.001' -and `$_.Status -eq 'Warning') -or (`$_.Id -eq 'SCT.DEV.002' -and `$_.Status -eq 'Fail') }) }
if (`$bad.Count -gt 0 -or `$$([bool]$Force)) { exit 1 }
exit 0
"@
    $run = @"
`$rows = @(Invoke-SctDeviceCheck -Repair $repairList$forceText -Confirm:`$false)
Write-Output (Get-SctDeviceSummaryLine -Result `$rows)
exit 0
"@
    $folder = Join-Path $OutputPath $Target
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $written = New-Object System.Collections.Generic.List[string]
    $save = {
        param($name, $text)
        $p = Join-Path $folder $name
        [IO.File]::WriteAllText($p, $text, $utf8)
        $written.Add($p)
    }
    $command = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File SccmToolkit-Device.ps1'
    switch ($Target) {
        'IntuneRemediation' {
            & $save 'Detect-SccmToolkitDevice.ps1' ($stamp + $body + $detect)
            if ($Repair.Count -gt 0) { & $save 'Remediate-SccmToolkitDevice.ps1' ($stamp + $body + $run) }
            & $save 'README.txt' "Intune admin center > Devices > Manage devices > Scripts and remediations > Create script package.`r`nDetection script file: Detect-SccmToolkitDevice.ps1`r`nRemediation script file: Remediate-SccmToolkitDevice.ps1 (present only when repairs were named at export)`r`nRun this script using the logged-on credentials: No`r`nRun script in 64-bit PowerShell: Yes`r`n"
        }
        'ConfigMgrRunScript' {
            & $save 'SccmToolkit-Device.ps1' ($stamp + $body + $run)
            & $save 'README.txt' "Configuration Manager console > Software Library > Scripts > Create Script > import SccmToolkit-Device.ps1.`r`nThe script must be approved before it can run (Software Library > Scripts > Approve/Deny).`r`nRun it from Assets and Compliance > Device Collections > right-click a collection > Run Script.`r`n"
        }
        'GroupPolicy' {
            & $save 'SccmToolkit-Device.ps1' ($stamp + $body + $run)
            & $save 'README.txt' "Copy SccmToolkit-Device.ps1 to a share that computer accounts can read.`r`nStartup script: Group Policy Management > edit the policy > Computer Configuration > Policies > Windows Settings > Scripts > Startup > PowerShell Scripts.`r`nOr a scheduled task: Computer Configuration > Preferences > Control Panel Settings > Scheduled Tasks, run as SYSTEM:`r`n$command`r`n"
        }
        default {
            & $save 'SccmToolkit-Device.ps1' ($stamp + $body + $run)
            & $save 'Install.cmd' "@echo off`r`n$command`r`nexit /b %ERRORLEVEL%`r`n"
            & $save 'README.txt' "Install command: Install.cmd`r`nRuns as: System`r`nDetection rule: file exists, %ProgramData%\SccmToolkit\Device\results.json`r`nIntune Win32 app: wrap this folder with the Microsoft Win32 Content Prep Tool first.`r`nConfiguration Manager: use this folder as the content source of a package or an application.`r`n"
        }
    }
    $written.ToArray()
}

function Export-SctDeviceReport {
    <#
    .SYNOPSIS
    Gathers the results files of many devices from a folder or share into one HTML page and one CSV file.
    .DESCRIPTION
    This is the receiving end that needs no service: devices copy their results to a share (setting ResultShare),
    and this command, run by a person, turns the folder into a report.

    READS: every *.json file in -Path (not subfolders) that holds a "Results" list written by Invoke-SctDeviceCheck.
    WRITES: devices.html (a summary per device, a count per check, every Fail, Warning and Investigate row, and the
    repairs that ran) and devices.csv (one line per device and check). Files that cannot be read are listed, not fatal.
    .PARAMETER Path
    Folder or share that holds the devices' results files.
    .PARAMETER OutputPath
    Folder to write devices.html and devices.csv to. Created when missing.
    .PARAMETER Title
    Heading of the page.
    .EXAMPLE
    Export-SctDeviceReport -Path \\server\share\SccmToolkit -OutputPath .\Output\devices
    .NOTES
    The report holds computer names and what the results hold: keep it out of public places.
    Not yet run on results from real devices.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $Path,
        [Parameter(Mandatory = $true)][string] $OutputPath,
        [string] $Title = 'Device results'
    )
    if (-not (Test-Path -LiteralPath $Path)) { throw "Folder not found: $Path" }
    $enc = { param($s) [System.Net.WebUtility]::HtmlEncode("$s") }
    $devices = New-Object System.Collections.Generic.List[object]
    $unread = New-Object System.Collections.Generic.List[string]
    foreach ($file in @(Get-ChildItem -LiteralPath $Path -Filter '*.json' -File | Sort-Object Name)) {
        try {
            $doc = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
            if ($null -eq $doc -or $null -eq $doc.PSObject.Properties['Results']) { $unread.Add("$($file.Name): not a device results file"); continue }
            $repairs = @()
            if ($null -ne $doc.PSObject.Properties['Repairs']) { $repairs = @($doc.Repairs) }
            $devices.Add([pscustomobject]@{ ComputerName = "$($doc.ComputerName)"; RanAt = "$($doc.RanAt)"; Version = "$($doc.Version)"; Results = @($doc.Results); Repairs = $repairs })
        }
        catch { $unread.Add("$($file.Name): $($_.Exception.Message)") }
    }
    $all = $devices.ToArray()
    $words = 'Fail', 'Warning', 'Investigate', 'Pass', 'Info', 'Skipped'
    $csv = New-Object System.Collections.Generic.List[object]
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<!DOCTYPE html><html><head><meta charset=`"utf-8`"><title>$(& $enc $Title)</title><style>body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#222}table{border-collapse:collapse;margin:8px 0 24px}th,td{border:1px solid #ccc;padding:4px 8px;text-align:left;vertical-align:top;font-size:13px}th{background:#f0f0f0}.Fail{background:#f8d0d0}.Warning{background:#fbe9b8}.Investigate{background:#dde6f7}</style></head><body>")
    [void]$sb.Append("<h1>$(& $enc $Title)</h1><p>$($all.Count) device(s). Written $((Get-Date).ToString('s')).</p>")
    [void]$sb.Append('<h2>Devices</h2><table><tr><th>Computer</th><th>Ran at</th><th>Tool version</th>')
    foreach ($w in $words) { [void]$sb.Append("<th>$w</th>") }
    [void]$sb.Append('<th>Fail and Warning</th></tr>')
    foreach ($d in $all) {
        [void]$sb.Append("<tr><td>$(& $enc $d.ComputerName)</td><td>$(& $enc $d.RanAt)</td><td>$(& $enc $d.Version)</td>")
        foreach ($w in $words) { [void]$sb.Append("<td>$(@($d.Results | Where-Object { $_.Status -eq $w }).Count)</td>") }
        $bad = @($d.Results | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Warning' } | ForEach-Object { $_.Id })
        [void]$sb.Append("<td>$(& $enc ($bad -join ', '))</td></tr>")
        foreach ($r in $d.Results) { $csv.Add([pscustomobject]@{ ComputerName = $d.ComputerName; RanAt = $d.RanAt; Id = $r.Id; Name = $r.Name; Status = $r.Status; Summary = $r.Summary }) }
    }
    [void]$sb.Append('</table><h2>Checks</h2><table><tr><th>Id</th><th>Check</th>')
    foreach ($w in $words) { [void]$sb.Append("<th>$w</th>") }
    [void]$sb.Append('</tr>')
    $rows = $csv.ToArray()
    foreach ($id in @($rows | ForEach-Object { $_.Id } | Sort-Object -Unique)) {
        $mine = @($rows | Where-Object { $_.Id -eq $id })
        [void]$sb.Append("<tr><td>$(& $enc $id)</td><td>$(& $enc $mine[0].Name)</td>")
        foreach ($w in $words) { [void]$sb.Append("<td>$(@($mine | Where-Object { $_.Status -eq $w }).Count)</td>") }
        [void]$sb.Append('</tr>')
    }
    [void]$sb.Append('</table><h2>Rows that need a look</h2><table><tr><th>Computer</th><th>Id</th><th>Status</th><th>Finding</th></tr>')
    foreach ($r in @($rows | Where-Object { $_.Status -eq 'Fail' -or $_.Status -eq 'Warning' -or $_.Status -eq 'Investigate' })) {
        [void]$sb.Append("<tr class=`"$($r.Status)`"><td>$(& $enc $r.ComputerName)</td><td>$(& $enc $r.Id)</td><td>$($r.Status)</td><td>$(& $enc $r.Summary)</td></tr>")
    }
    [void]$sb.Append('</table><h2>Repairs</h2><table><tr><th>Computer</th><th>Repair</th><th>Outcome</th><th>Message</th></tr>')
    foreach ($d in $all) { foreach ($e in $d.Repairs) { [void]$sb.Append("<tr><td>$(& $enc $d.ComputerName)</td><td>$(& $enc $e.Name)</td><td>$(& $enc $e.Outcome)</td><td>$(& $enc $e.Message)</td></tr>") } }
    [void]$sb.Append('</table>')
    if ($unread.Count -gt 0) {
        [void]$sb.Append('<h2>Files that could not be used</h2><ul>')
        foreach ($u in $unread) { [void]$sb.Append("<li>$(& $enc $u)</li>") }
        [void]$sb.Append('</ul>')
    }
    [void]$sb.Append('</body></html>')
    if (-not (Test-Path -LiteralPath $OutputPath)) { New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null }
    $html = Join-Path $OutputPath 'devices.html'
    $csvPath = Join-Path $OutputPath 'devices.csv'
    [IO.File]::WriteAllText($html, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    $rows | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8
    [pscustomobject]@{ Devices = $all.Count; Unread = $unread.Count; Html = $html; Csv = $csvPath }
}


# The path of this file, so Export-SctDeviceScript can copy it.
$script:SctDeviceSourcePath = $PSCommandPath

# ===== MODULE ENDING (exported files are cut here; the module's public commands are listed in the .psd1) =====
