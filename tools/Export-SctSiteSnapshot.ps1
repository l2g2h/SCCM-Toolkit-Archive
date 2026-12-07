<#
.SYNOPSIS
Writes a read-only snapshot of how a Configuration Manager site stores its settings, for building and
correcting checks. A tool for people who maintain this toolkit, not part of an assessment.

.DESCRIPTION
WHY IT EXISTS
  Many checks read settings that Microsoft does not document. Their names can only be learned from a live
  site. This script collects, in one pass, what a maintainer needs to write or correct a check without
  going back to the site for each question.

WHAT IT READS (everything is a read; nothing is changed)
  1. The names of all classes in the site namespace.
  2. The property list (name, type, lazy or not) of the classes checks use or may use.
  3. The site control data: every component, client component, client config item and site system role with
     its property names and values, and the names of its property lists.
  4. Row counts, and one sample row, of the data classes.
  5. A few facts about the server itself: Windows version, Configuration Manager services, setup registry values.

WHERE TO RUN IT
  A lab or a small site. Section 8 reads every row of each data class to count it, which is slow on a site
  with many thousands of clients. It is not something to run at a customer without thinking.

WHAT IT LEAVES OUT ON PURPOSE
  Values of properties whose name suggests a secret or a certificate (password, key, certificate, PFX, hash,
  thumbprint, token, secret, serialized) are replaced by "<hidden>". Every other value is cut to 100
  characters. Account names, server names and the site code DO appear: the snapshot is for private use and
  must never be put in GitHub, an issue or a pull request.

WHAT IT WRITES
  A folder <OutputRoot>\snapshot-<yyyyMMdd-HHmmss>\ with text files, and the same folder as a .zip beside it.

.PARAMETER SiteServer
Server that hosts the SMS Provider. Default: localhost.

.PARAMETER SiteCode
Three-character site code. Found automatically when left out.

.PARAMETER OutputRoot
Where to write. Default: .\Output in the folder you run from.

.PARAMETER SkipRowCounts
Leave out file 08 (row counts and one sample row per data class). That file reads every row of about fifty
classes to count them, which is fine in a lab and slow on a large site. Use this switch on a production site;
the other nine files only read settings and class definitions.

.EXAMPLE
.\tools\Export-SctSiteSnapshot.ps1

.EXAMPLE
.\tools\Export-SctSiteSnapshot.ps1 -SkipRowCounts
On a large or production site: settings and class definitions only.

.NOTES
Works in Windows PowerShell 5.1 and PowerShell 7. MIT License. See docs\04-maintaining.md.
#>
[CmdletBinding()]
param(
    [string] $SiteServer = 'localhost',
    [string] $SiteCode,
    [string] $OutputRoot = (Join-Path (Get-Location) 'Output'),
    [switch] $SkipRowCounts
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$started = Get-Date
$local = ($SiteServer -in @('localhost', '.', $env:COMPUTERNAME))
$cim = @{}
if (-not $local) { $cim['ComputerName'] = $SiteServer }

if (-not $SiteCode) {
    $provider = @(Get-CimInstance @cim -Namespace 'root\sms' -Query 'SELECT SiteCode, ProviderForLocalSite FROM SMS_ProviderLocation')
    $own = @($provider | Where-Object { $_.ProviderForLocalSite }) | Select-Object -First 1
    if (-not $own) { $own = $provider | Select-Object -First 1 }
    if (-not $own) { throw "No SMS Provider found on '$SiteServer'." }
    $SiteCode = $own.SiteCode
}
$ns = "root\sms\site_$SiteCode"
$folder = Join-Path $OutputRoot ('snapshot-' + $started.ToString('yyyyMMdd-HHmmss'))
[void](New-Item -ItemType Directory -Path $folder -Force)
Write-Host "Snapshot of site $SiteCode on $SiteServer -> $folder"

# ---- helpers -------------------------------------------------------------------------------------------
$secretPattern = 'pass|pwd|key|cert|pfx|hash|thumb|token|secret|serializ|credential'
function Format-Value {
    # One value as short, safe text: secrets hidden by property name, everything cut to 100 characters.
    param([string] $Name, $Value)
    if ($null -eq $Value) { return '' }
    if ($Name -match $secretPattern) { if ("$Value") { return '<hidden>' } else { return '' } }
    $text = ''
    if ($Value -is [array]) { $text = '[' + (($Value | Select-Object -First 8 | ForEach-Object { "$_" }) -join '; ') + ']' + $(if ($Value.Count -gt 8) { " (+$($Value.Count - 8) more)" } else { '' }) }
    else { $text = "$Value" }
    $text = $text -replace '\s+', ' '
    if ($text.Length -gt 100) { $text = $text.Substring(0, 100) + '...' }
    return $text
}
function Write-Section {
    # Runs one section, writes its lines to a file, never lets one failure stop the rest.
    param([string] $File, [string] $Title, [scriptblock] $Body)
    $path = Join-Path $folder $File
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("# $Title")
    $lines.Add("# site $SiteCode, $($started.ToString('yyyy-MM-dd HH:mm'))")
    try { foreach ($line in (& $Body)) { $lines.Add([string]$line) } }
    catch { $lines.Add("SECTION FAILED: $($_.Exception.Message)") }
    [System.IO.File]::WriteAllLines($path, $lines, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ('  {0,-34} {1,6} lines  {2,5:N1}s' -f $File, $lines.Count, $watch.Elapsed.TotalSeconds)
}
function Get-Rows {
    param([string] $Query, [string] $Namespace = $ns)
    @(Get-CimInstance @cim -Namespace $Namespace -Query $Query -ErrorAction Stop)
}
function Format-Embedded {
    # The lines for one site control item: its Props and the names (and values) of its PropLists.
    param($Item, [string] $Label)
    "== $Label"
    $props = $null; $lists = $null
    if ($Item.PSObject.Properties['Props']) { $props = $Item.Props }
    if ($Item.PSObject.Properties['PropLists']) { $lists = $Item.PropLists }
    foreach ($p in @($props)) {
        if ($null -eq $p) { continue }
        '   prop  {0,-42} Value={1,-12} Value1={2} | Value2={3}' -f $p.PropertyName, (Format-Value $p.PropertyName $p.Value), (Format-Value $p.PropertyName $p.Value1), (Format-Value $p.PropertyName $p.Value2)
    }
    foreach ($l in @($lists)) {
        if ($null -eq $l) { continue }
        '   list  {0,-42} {1} value(s): {2}' -f $l.PropertyListName, @($l.Values).Count, (Format-Value $l.PropertyListName @($l.Values))
    }
}

# ---- 1. class names ------------------------------------------------------------------------------------
Write-Section '01-class-names.txt' 'All class names in the site namespace' {
    @(Get-CimClass @cim -Namespace $ns -ErrorAction Stop | ForEach-Object { $_.CimClassName } | Where-Object { $_ -notlike '__*' } | Sort-Object)
}

# ---- 2. class schemas ----------------------------------------------------------------------------------
$schemaPattern = 'CoMgmt|Comanage|Azure|AAD|Cloud|BitLocker|ClientSettings|Baseline|DPStatus|DistributionDPStatus|PackageStatus|Alert$|DeploymentSummary|Autopilot|CMUpdate|MaintenanceWindow|PhasedDeployment|EndpointProtection|Antimalware|Firewall|ContentDistribution|^SMS_SCI_'
$schemaNames = @('SMS_Site', 'SMS_Collection', 'SMS_CollectionSettings', 'SMS_Application', 'SMS_Package', 'SMS_Program', 'SMS_TaskSequencePackage',
    'SMS_BootImagePackage', 'SMS_ImagePackage', 'SMS_DriverPackage', 'SMS_ConfigurationPolicy', 'SMS_ConfigurationBaselineInfo', 'SMS_ConfigurationItem',
    'SMS_Client_ComanagementState', 'SMS_CH_SummaryCurrent', 'SMS_CH_ClientSummary', 'SMS_R_System', 'SMS_Admin', 'SMS_Role', 'SMS_SecuredCategory',
    'SMS_ADForest', 'SMS_Boundary', 'SMS_BoundaryGroup', 'SMS_ComponentSummarizer', 'SMS_SiteSystemSummarizer', 'SMS_SUPSyncStatus', 'SMS_AutoDeployment',
    'SMS_DeploymentSummary', 'SMS_DPGroupInfo', 'SMS_DistributionPointInfo', 'SMS_DistributionPointGroup', 'SMS_SystemResourceList', 'SMS_ClientSettings',
    'SMS_ClientSettingsAssignment', 'SMS_SoftwareUpdate', 'SMS_UpdateGroupAssignment', 'SMS_AuthorizationList', 'SMS_Query', 'SMS_Identification',
    'SMS_ISVCatalogs', 'SMS_Scripts', 'SMS_CM_UpdatePackages', 'SMS_ServiceWindow', 'SMS_DistributionPointInfo')
Write-Section '02-class-schemas.txt' 'Properties of the classes checks use or may use (lazy = not filled by a query)' {
    $all = @(Get-CimClass @cim -Namespace $ns -ErrorAction Stop)
    $wanted = @($all | Where-Object { $schemaNames -contains $_.CimClassName -or $_.CimClassName -match $schemaPattern } | Sort-Object CimClassName)
    foreach ($class in $wanted) {
        "== $($class.CimClassName)"
        foreach ($property in ($class.CimClassProperties | Sort-Object Name)) {
            $flags = @($property.Qualifiers | Where-Object { $_.Name -in @('lazy', 'key', 'enumeration') } | ForEach-Object { $_.Name }) -join ','
            '   {0,-44} {1,-16} {2}' -f $property.Name, $property.CimType, $flags
        }
    }
}

# ---- 3. site control data ------------------------------------------------------------------------------
Write-Section '03-site-components.txt' 'SMS_SCI_Component: every component with its properties and property lists' {
    foreach ($item in (Get-Rows 'SELECT * FROM SMS_SCI_Component' | Sort-Object ComponentName, ItemName)) { Format-Embedded $item "$($item.ComponentName)  [item $($item.ItemName)]" }
}
Write-Section '04-client-components.txt' 'SMS_SCI_ClientComp: client components (flags, properties, lists)' {
    foreach ($item in (Get-Rows 'SELECT * FROM SMS_SCI_ClientComp' | Sort-Object ClientComponentName)) { Format-Embedded $item "$($item.ClientComponentName)  Flags=$($item.Flags)" }
}
Write-Section '05-client-config.txt' 'SMS_SCI_ClientConfig: client config items' {
    foreach ($item in (Get-Rows 'SELECT * FROM SMS_SCI_ClientConfig' | Sort-Object ItemName)) { Format-Embedded $item "$($item.ItemName)  Flags=$($item.Flags)" }
}
Write-Section '06-site-system-roles.txt' 'SMS_SCI_SysResUse: every site system role with its properties' {
    foreach ($item in (Get-Rows 'SELECT * FROM SMS_SCI_SysResUse' | Sort-Object RoleName, NetworkOSPath)) { Format-Embedded $item "$($item.RoleName)  on $($item.NetworkOSPath)" }
}
Write-Section '07-site-definition.txt' 'SMS_SCI_SiteDefinition and other single site control items' {
    foreach ($item in (Get-Rows 'SELECT * FROM SMS_SCI_SiteDefinition')) { Format-Embedded $item "SMS_SCI_SiteDefinition $($item.SiteCode)" }
    foreach ($class in @('SMS_SCI_SCProperty', 'SMS_SCI_SCPropertyList', 'SMS_SCI_Configuration', 'SMS_SCI_Address', 'SMS_SCI_SQLTask')) {
        "== $class"
        try {
            foreach ($row in (Get-Rows "SELECT * FROM $class")) {
                $parts = @()
                # These rows are "name of a setting" + "its value" pairs. The setting's name is in PropertyName
                # or PropertyListName, so the secret test has to look at that name too, not only at the
                # column name (fault found on the first live run: certificate hashes were written out).
                $settingName = ''
                foreach ($nameColumn in @('PropertyName', 'PropertyListName')) {
                    $c = $row.CimInstanceProperties | Where-Object { $_.Name -eq $nameColumn } | Select-Object -First 1
                    if ($c -and $c.Value) { $settingName = [string]$c.Value }
                }
                foreach ($p in $row.CimInstanceProperties) {
                    if ($p.Name -in @('Props', 'PropLists', 'AddressScheduleEnabled', 'UsageSchedule', 'RateLimitingSchedule')) { continue }
                    $testName = $p.Name
                    if ($p.Name -in @('Value', 'Value1', 'Value2', 'Values')) { $testName = "$settingName $($p.Name)" }
                    $v = Format-Value $testName $p.Value
                    if ($v -ne '') { $parts += "$($p.Name)=$v" }
                }
                '   ' + ($parts -join ' | ')
            }
        }
        catch { "   FAILED: $($_.Exception.Message)" }
    }
}

# ---- 4. counts and samples -----------------------------------------------------------------------------
$dataClasses = @('SMS_R_System', 'SMS_R_User', 'SMS_Collection', 'SMS_Application', 'SMS_DeploymentType', 'SMS_Package', 'SMS_Program', 'SMS_TaskSequencePackage',
    'SMS_BootImagePackage', 'SMS_ImagePackage', 'SMS_OperatingSystemInstallPackage', 'SMS_DriverPackage', 'SMS_SoftwareUpdatesPackage', 'SMS_AuthorizationList',
    'SMS_AutoDeployment', 'SMS_UpdateGroupAssignment', 'SMS_ConfigurationBaselineInfo', 'SMS_ConfigurationPolicy', 'SMS_ClientSettings', 'SMS_ClientSettingsAssignment',
    'SMS_DeploymentSummary', 'SMS_Advertisement', 'SMS_ApplicationAssignment', 'SMS_DistributionPointInfo', 'SMS_DistributionPointGroup', 'SMS_DPGroupInfo',
    'SMS_DistributionDPStatus', 'SMS_PackageStatusDistPointsSummarizer', 'SMS_Boundary', 'SMS_BoundaryGroup', 'SMS_Admin', 'SMS_Role', 'SMS_SecuredCategory',
    'SMS_ADForest', 'SMS_Alert', 'SMS_Client_ComanagementState', 'SMS_CH_SummaryCurrent', 'SMS_SUPSyncStatus', 'SMS_SiteSystemSummarizer', 'SMS_Site',
    'SMS_Identification', 'SMS_AAD_Tenant_Ex', 'SMS_AAD_Application_Ex', 'SMS_Azure_CloudService', 'SMS_AzureService', 'SMS_CoMgmtConfigs', 'SMS_BitLockerManagementSettings',
    'SMS_ServiceWindow', 'SMS_PhasedDeployment', 'SMS_CM_UpdatePackages', 'SMS_ObjectContainerNode', 'SMS_Query', 'SMS_Scripts', 'SMS_ISVCatalogs', 'SMS_AntimalwareSettings')
# Names corrected after the first live run: SMS_MaintenanceWindow, SMS_CMUpdatePackages, SMS_Script and
# SMS_StatusMessageQuery are not classes on 2603.
if ($SkipRowCounts) { Write-Host '  08-counts-and-samples.txt          skipped (-SkipRowCounts)' }
else {
Write-Section '08-counts-and-samples.txt' 'Row count of each data class, and its first row (values cut, secrets hidden, lazy properties show empty)' {
    foreach ($class in $dataClasses) {
        try {
            # @( ) matters: under strict mode a single row, or none, has no Count (fault found on the first live run).
            $rows = @(Get-Rows "SELECT * FROM $class")
            "== $class : $($rows.Count) row(s)"
            $first = $rows | Select-Object -First 1
            if ($first) {
                foreach ($p in ($first.CimInstanceProperties | Sort-Object Name)) {
                    $v = Format-Value $p.Name $p.Value
                    if ($v -ne '') { '   {0,-44} {1}' -f $p.Name, $v }
                }
            }
        }
        catch { "== $class : FAILED: $($_.Exception.Message)" }
    }
}
}
Write-Section '09-lists.txt' 'Short lists that checks count: names only' {
    $lists = @(
        @{ Title = 'Collections (id, name, refresh type, members, limiting collection)'; Query = 'SELECT CollectionID, Name, RefreshType, MemberCount, LimitToCollectionID, CollectionVariablesCount FROM SMS_Collection'; Props = @('CollectionID', 'Name', 'RefreshType', 'MemberCount', 'LimitToCollectionID', 'CollectionVariablesCount') }
        @{ Title = 'Site system roles'; Query = 'SELECT RoleName, ServerName, SiteCode FROM SMS_SystemResourceList'; Props = @('RoleName', 'ServerName', 'SiteCode') }
        @{ Title = 'Security roles'; Query = 'SELECT RoleName, IsBuiltIn, NumberOfAdmins FROM SMS_Role'; Props = @('RoleName', 'IsBuiltIn', 'NumberOfAdmins') }
        @{ Title = 'Configuration policies'; Query = 'SELECT LocalizedDisplayName, CategoryInstance_UniqueIDs, IsAssigned, CIType_ID FROM SMS_ConfigurationPolicy'; Props = @('LocalizedDisplayName', 'IsAssigned', 'CIType_ID', 'CategoryInstance_UniqueIDs') }
        @{ Title = 'Client settings'; Query = 'SELECT Name, Type, Priority, Enabled FROM SMS_ClientSettings'; Props = @('Name', 'Type', 'Priority', 'Enabled') }
        @{ Title = 'Alerts not in the normal state'; Query = 'SELECT Name, AlertState, Severity, TypeInstanceID FROM SMS_Alert WHERE AlertState <> 3'; Props = @('Name', 'AlertState', 'Severity', 'TypeInstanceID') }
        @{ Title = 'Component summarizer since midnight, not OK'; Query = "SELECT ComponentName, Status, State, Errors, Warnings FROM SMS_ComponentSummarizer WHERE TallyInterval='0001128000100008' AND Status <> 0"; Props = @('ComponentName', 'Status', 'State', 'Errors', 'Warnings') }
        @{ Title = 'Site system summarizer'; Query = 'SELECT Role, SiteSystem, Status, PercentFree FROM SMS_SiteSystemSummarizer'; Props = @('Role', 'SiteSystem', 'Status', 'PercentFree') }
    )
    foreach ($list in $lists) {
        "== $($list.Title)"
        try {
            foreach ($row in (Get-Rows $list.Query)) {
                '   ' + (($list.Props | ForEach-Object { "$_=" + (Format-Value $_ $row.$_) }) -join ' | ')
            }
        }
        catch { "   FAILED: $($_.Exception.Message)" }
    }
}

# ---- 5. the server itself ------------------------------------------------------------------------------
Write-Section '10-server.txt' 'The server that hosts the SMS Provider' {
    try { $os = Get-CimInstance @cim -ClassName Win32_OperatingSystem; "Windows: $($os.Caption) $($os.Version), last boot $($os.LastBootUpTime)" } catch { "Windows: FAILED $($_.Exception.Message)" }
    "PowerShell running this script: $($PSVersionTable.PSVersion)"
    '== Configuration Manager and related services'
    try {
        foreach ($service in (Get-CimInstance @cim -Query "SELECT Name, DisplayName, State, StartMode, StartName FROM Win32_Service WHERE Name LIKE 'SMS%' OR Name LIKE 'CCM%' OR Name LIKE 'MSSQL%' OR Name LIKE 'SQL%' OR Name LIKE 'Wsus%' OR Name = 'W3SVC' OR Name LIKE 'Report%' OR Name = 'WinRM' OR Name LIKE 'CONFIGURATION_MANAGER%' OR Name LIKE 'AI_UPDATE%'" | Sort-Object Name)) {
            '   {0,-38} {1,-9} {2,-9} {3}' -f $service.Name, $service.State, $service.StartMode, $service.StartName
        }
    }
    catch { "   FAILED: $($_.Exception.Message)" }
    if ($local) {
        foreach ($key in @('HKLM:\SOFTWARE\Microsoft\SMS\Setup', 'HKLM:\SOFTWARE\Microsoft\SMS\Identification', 'HKLM:\SOFTWARE\Microsoft\SMS\SQL Server', 'HKLM:\SOFTWARE\Microsoft\SMS\Providers', 'HKLM:\SOFTWARE\Microsoft\SMS\Security')) {
            "== registry $key"
            try {
                $values = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
                foreach ($p in ($values.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | Sort-Object Name)) { '   {0,-40} {1}' -f $p.Name, (Format-Value $p.Name $p.Value) }
            }
            catch { "   not read: $($_.Exception.Message)" }
        }
        '== sub keys of HKLM:\SOFTWARE\Microsoft\SMS'
        try { Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\SMS' -ErrorAction Stop | ForEach-Object { '   ' + $_.PSChildName } } catch { "   not read: $($_.Exception.Message)" }
    }
    else { '== registry: skipped, not a local run' }
}

# ---- zip it --------------------------------------------------------------------------------------------
$zip = "$folder.zip"
try { Compress-Archive -Path (Join-Path $folder '*') -DestinationPath $zip -Force; Write-Host "Zip:     $zip" }
catch { Write-Warning "Could not make the zip: $($_.Exception.Message). Use the folder instead." }
Write-Host ('Done in {0:N0}s. Folder: {1}' -f ((Get-Date) - $started).TotalSeconds, $folder)
Write-Host 'The snapshot names servers, accounts and the site code. Keep it out of GitHub and other public places.'
