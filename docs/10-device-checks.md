# Device checks and opt-in repairs (module SccmToolkit.Device)

State: first version, 0.1.0. Built and unit-tested with made-up data. **Not yet run on a real device.** Nothing
here has been uploaded to Intune or Configuration Manager.

The site module looks at the site from the outside. This module runs ON a Windows device and answers three
questions: is the Configuration Manager client healthy, how is the device joined and co-managed, and is it ready
to have the client removed.

## The rule about repairs

A run without `-Repair` changes nothing on the device except its own results folder.

A repair runs only when both are true:

1. it was named: with `-Repair` on the command line, in the `Repair` line of the DEFAULTS block at the top of
   the script, or when a file was exported, and
2. the check it belongs to reported Fail or Warning on that device.

The second condition only ever stops a repair; it never starts one. A repair that was not named does not run,
whatever the checks find. Naming a repair on a device that does not have that problem does nothing and is
recorded as `NotNeeded`.

`-Force` removes the second condition for the repairs you named: they run on every device, problem or not.
`-Force` alone, with no `-Repair`, runs nothing.

| You run | Device has the problem | What happens |
|---|---|---|
| no `-Repair` | yes or no | nothing is changed |
| `-Repair ClientService` | yes | that repair runs |
| `-Repair ClientService` | no | nothing is changed; recorded as `NotNeeded` |
| `-Repair ClientService -Force` | no | that repair runs anyway; recorded with `Forced` |
| `-Force` | yes or no | nothing is changed |

There is no settings file: every limit and path, and the optional `Repair` line, are set in the block at the top
of the script. `-WhatIf` shows what each named repair would do and changes nothing.

## Run it by hand

Run in an elevated PowerShell window on the device.

```powershell
Import-Module .\src\SccmToolkit.Device\SccmToolkit.Device.psd1 -Force
Invoke-SctDeviceCheck | Format-Table Id, Status, Summary -Wrap      # checks only
Get-SctDeviceRepair | Format-Table -Wrap                             # what repairs exist
Invoke-SctDeviceCheck -Repair ClientService, ProvisioningMode -WhatIf
Invoke-SctDeviceCheck -Repair ClientService
Invoke-SctDeviceCheck -Repair HardwareInventory -Force               # run it even where the check is content
```

## Checks

| Id | Check | Reads | Verdict | Repair |
|---|---|---|---|---|
| SCT.DEV.001 | Client version | service CcmExec; WMI root\ccm SMS_Client | Info with no minimum set; else Pass or Warning; Skipped without a client | |
| SCT.DEV.002 | Client service running, automatic | service CcmExec | Fail when not running or disabled; Warning when not Automatic | ClientService |
| SCT.DEV.003 | WMI repository consistent | winmgmt /verifyrepository | Fail when inconsistent; Investigate on unknown wording (English only) | WmiRepository |
| SCT.DEV.004 | Assigned site and management point | WMI root\ccm SMS_Authority | Fail when no site; else Info | |
| SCT.DEV.005 | Services the client depends on | BITS, wuauserv, Winmgmt, CryptSvc | Fail when one is missing or disabled | DependentService |
| SCT.DEV.006 | Hardware inventory age | WMI root\ccm\invagt InventoryActionStatus | Warning when never run or older than MaxHardwareInventoryDays | HardwareInventory |
| SCT.DEV.007 | Provisioning mode | registry CCM\CcmExec ProvisioningMode | Fail when true | ProvisioningMode |
| SCT.DEV.008 | Client cache | WMI root\ccm\SoftMgmtAgent CacheConfig | Info; with ClientCacheSizeMB set, Pass or Warning | ClientCacheSize |
| SCT.DEV.009 | Pending restart | two registry keys | Warning when either exists | |
| SCT.DEV.010 | Free space on the system drive | Win32_LogicalDisk | Warning under MinFreeDiskGB | |
| SCT.DEV.011 | Co-management value and workloads | registry CCM CoManagementFlags | Info | |
| SCT.DEV.012 | Intune enrollment | registry Enrollments, ProviderID MS DM Server | Pass one; Warning none; Investigate several | |
| SCT.DEV.013 | Join state | dsregcmd /status | Info; tenant and device Ids are not kept | |
| SCT.DEV.014 | Management certificates | stores My and SMS: subject, issuer, end date | Fail expired; Warning within CertificateWarningDays; Info none found | |
| SCT.DEV.015 | Windows Update scan source | registry Policies\...\WindowsUpdate | Warning when every update class points at WSUS; else Info | |
| SCT.DEV.016 | Intune Management Extension | service IntuneManagementExtension | Info | |
| SCT.DEV.017 | Leftovers of the client | service CcmExec; known folders, file, registry keys, certificate store | Info with the client installed; without it Pass when clean, Warning when leftovers remain | RemoveClient and three clean-up steps |

Priority (accepted 2026-12-07, to be reviewed after the first real run). High: 002, 003, 007, 012, 014, 015.
Medium: 001, 004, 005, 006, 009, 010, 017. Low: 008, 011, 013, 016. Same rule as the site checks: High stops
management or a cutover, Medium needs cleanup or a decision, Low is a fact for planning.

| SCT.DEV.018 | DNS points to this computer (Medium) | the computer's DNS name, DNS, its adapter addresses | Pass when DNS returns one of its addresses; Warning on a stale record; Investigate when the name does not resolve | |
| SCT.DEV.019 | Cloud Kerberos trust tickets (Low) | dsregcmd /status: AzureAdPrt, CloudTgt, OnPremTgt | Info always (report only). Windows shows these lines only to a signed-in user, so a run as SYSTEM reports that they were not shown. Pairs with pack test MP.CMMIG.3003 | |
| SCT.DEV.020 | Windows restarted recently (Medium) | WMI Win32_OperatingSystem LastBootUpTime | Warning when more than `MaxDaysSinceRestart` days ago; Pass otherwise | |
| SCT.DEV.021 | No device has a driver problem (Low) | WMI Win32_PnPEntity, error code not 0 (22, disabled by a person, left out) | Warning with up to ten names and codes; Pass when none | |
| SCT.DEV.022 | Client log files are large enough (Low) | Registry HKLM\SOFTWARE\Microsoft\CCM\Logging\@Global LogMaxSize, LogMaxHistory | Skipped when no client; Warning when below `ClientLogSizeKB`; Pass otherwise | ClientLogSize |
| SCT.DEV.023 | Windows Update scanned recently (Medium) | The Windows Update agent's LastSearchSuccessDate | Warning when older than `MaxUpdateScanDays` or never; Investigate when the agent cannot be asked | UpdateScanPolicyFile, UpdateScanPolicyFileAnyDevice |

A check that throws becomes an Investigate row; it never stops the run. Skipped means there is nothing to judge
(the client is not installed). Each function's help has READS, DECIDES, WHY and its Microsoft Learn page.

## Repairs

| Name | Belongs to | Changes |
|---|---|---|
| ClientService | SCT.DEV.002 | Sets service CcmExec to Automatic and starts it |
| WmiRepository | SCT.DEV.003 | Runs `winmgmt /salvagerepository` (the heaviest one; asks for confirmation when run by hand) |
| DependentService | SCT.DEV.005 | Start type only, only for a Disabled service: BITS and wuauserv to Manual, Winmgmt and CryptSvc to Automatic |
| HardwareInventory | SCT.DEV.006 | Asks the client to start a hardware inventory cycle |
| ProvisioningMode | SCT.DEV.007 | Calls the client's SetClientProvisioningMode with false |
| ClientCacheSize | SCT.DEV.008 | Sets the cache limit to `ClientCacheSizeMB` (applies when the client service next starts) |
| ClientLogSize | SCT.DEV.022 | Sets the size limit of the client's log files to `ClientLogSizeKB` (applies when the client service next starts) |
| UpdateScanPolicyFile | SCT.DEV.023 | On a domain-joined device only: keeps a copy of the local Group Policy file (`registry.pol`), deletes it and runs `gpupdate /force`. Refused on a device with no domain |
| UpdateScanPolicyFileAnyDevice | SCT.DEV.023 | The classic tool's form: deletes `registry.pol` on any device, keeps no copy, runs `gpupdate /force`. On a device with no domain, locally set policies in that file are lost |
| RefreshComplianceState | (a change, no check) | Asks the client to resend its software update compliance state |

## Reinstalling the client (a change, only when named)

`ReinstallClient` runs `ccmsetup.exe` when one of these is true: the client is not installed, its service is not
running, or `MinimumClientVersion` is set and the client is below it. Otherwise it does nothing. These are the
cases the classic client-health tool reinstalls for.

| Setting (top of the script) | Meaning |
|---|---|
| `ClientSetupPath` | Folder or full path of `ccmsetup.exe`, usually the site's Client share. Empty: `%windir%\ccmsetup\ccmsetup.exe` if an earlier install left it, otherwise the step refuses |
| `ClientManagementPoint` | Added as `/mp:<name>`: ccmsetup downloads the client files from that management point |
| `ClientInstallProperty` | Install properties, for example `SMSSITECODE=CON`, `FSP=...` |
| `InstallTimeoutMinutes` | How long to wait for the client service to run (30) |
| `MinimumClientVersion` | Below this, the client is reinstalled |

```powershell
Invoke-SctDeviceCheck -Repair ReinstallClient -WhatIf
Invoke-SctDeviceCheck -Repair ReinstallClient
```

It cannot be named together with `RemoveClient`. For devices that only reach the internet Microsoft's route is
different: deploy `ccmsetup.msi` from Intune with a `CCMSETUPCMD` line, or use the cloud management gateway; this
step does not do that. Sources:
https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties and
https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers

### What the classic client-health tool covers that this module does not yet

Built from that list: the cache size check and repair, the DNS record check, the compliance state refresh, and
(chosen by the maintainer on 2026-12-08) days since restart, driver problems, client log size with its repair,
and update scan age with two repairs (each repair only when named).

About the two update scan repairs: the classic tool treats a scan that keeps failing as a damaged local Group
Policy file, deletes `%windir%\System32\GroupPolicy\Machine\registry.pol` and runs `gpupdate /force`. Group
Policy rebuilds the file on a domain-joined device. On a device with no domain nothing rebuilds it, and policies
set in local Group Policy on that computer are gone (settings from Intune are not in that file). The maintainer
chose to have both a guarded form (domain-joined only, a copy is kept) and the classic form. Neither is a
general cure for a device that does not scan; try them with `-WhatIf` first.

Still not built, listed so the gap is visible: a required-updates share, the local client database check, a
restart prompt for the user, and running any of it automatically on every run.

## Removing the client (changes, each only when named)

The maintainer chose all three forms (2026-12-07): a report, the supported uninstall with verification, and
clean-up of leftovers as separately named steps.

| Name | What it does | Documented by Microsoft |
|---|---|---|
| (check SCT.DEV.017) | Report only: what is there, what was left | - |
| RemoveClient | Runs `%windir%\ccmsetup\ccmsetup.exe /uninstall`, waits up to RemovalTimeoutMinutes (15) for the client service to go, then the check reports what is left. Deletes nothing itself | Yes |
| RemoveClientFolders | Deletes leftover `%windir%\CCM`, `%windir%\ccmsetup`, `%windir%\ccmcache` and `%windir%\SMSCFG.ini` | No |
| RemoveClientRegistry | Deletes leftover `HKLM:\SOFTWARE\Microsoft\CCM`, `CCMSetup` and `SMS` | No |
| RemoveClientCertificates | Deletes the certificates in the local machine store `SMS` | No |

Rules: none runs unless named. The three clean-up steps refuse to run while the client is installed, with or
without `-Force`. All four ask for confirmation when run by hand and honour `-WhatIf`. The list of leftovers is
general product knowledge and lives in one table, `$script:SctDeviceRemnant`; the WMI namespace `root\ccm` is not
touched. The Windows Update scan-source values are reported by SCT.DEV.015 and not changed: Microsoft's advice
is to set them by policy.

```powershell
Invoke-SctDeviceCheck -Repair RemoveClient -WhatIf
Invoke-SctDeviceCheck -Repair RemoveClient
Invoke-SctDeviceCheck -Repair RemoveClientFolders, RemoveClientRegistry, RemoveClientCertificates
Export-SctDeviceScript -Target IntuneRemediation -Repair RemoveClient -OutputPath .\out
```

In an exported Intune pair the detect file exits 1 while the client is installed (RemoveClient named) or while
leftovers remain on a device without the client (a clean-up step named).

Before removing clients, read the site checks SCT.CLIENT.001 (automatic client push) and SCT.CLIENT.004
(software update-based installation): either can put the client back.

## Settings

Every limit and switch is in the DEFAULTS block at the top of `SccmToolkit.Device.psm1`, and only there: there is
no settings file (maintainer's decision, 2026-12-07). To use other values, edit that block; for another customer,
edit a copy of the script. Exported files carry the block as it is at the moment of export.

| Name | Default | Meaning |
|---|---|---|
| Repair | none | Repairs and changes allowed on every run. |
| ClientCacheSizeMB | 0 | The cache limit clients should have. 0: report it, judge nothing |
| MaxDaysSinceRestart | 7 | The classic client-health tool's default (chosen 2026-12-08) |
| ClientLogSizeKB | 4096 | The classic client-health tool's default (chosen 2026-12-08) |
| MaxUpdateScanDays | 30 | The classic client-health tool's default (chosen 2026-12-08) |
| MinimumClientVersion | empty | Empty: report the version, judge nothing |
| MaxHardwareInventoryDays | 10 | The classic client-health tool's default |
| MinFreeDiskGB | 10 | The classic client-health tool's default |
| CertificateWarningDays | 30 | This tool's own choice |
| SkipCheck | none | Check Ids to leave out |
| LocalPath | %ProgramData%\SccmToolkit\Device | Folder for results.json and device.log |
| ResultShare | empty (off) | Share to copy the results file to, as `<computer name>.json` |
| ResultUri | empty (off) | https address to post the results JSON to; http is refused |

## Results

Always: `results.json` (tool, version, computer name, time, result rows, repair records) and `device.log` in
LocalPath. Optional, each off until filled in: a copy to a file share, and an https post of the same JSON. A failed
copy or post is written to the log and never fails the run. A receiving service for the post is not built.

### One report from many devices

```powershell
Export-SctDeviceReport -Path \server\share\SccmToolkit -OutputPath .\Output\devices
```

Reads every results file in the folder and writes `devices.html` (a line per device, a count per check, every
Fail, Warning and Investigate row, the repairs that ran) and `devices.csv` (a line per device and check). Files
it cannot use are listed at the end of the page.

Results hold the computer name, the site code, a management point name and possibly a WSUS address. Keep them out
of public places.

## Files for deployment

```powershell
Export-SctDeviceScript -Target IntuneRemediation -Repair ClientService -OutputPath .\out
Export-SctDeviceScript -OutputPath .\out          # asks where the files will be used
```

The files are self-contained copies of the module (about 80 KB) with a short ending. Intune platform scripts
must be under 200 KB (https://learn.microsoft.com/intune/device-management/tools/run-powershell-scripts-windows);
a unit test keeps the exported files under that. Microsoft's Remediations page states no size limit.
Add `-Force` at export to write the named repairs so they run on every device the file reaches; the Intune
detect file then always exits 1. Only the repairs named at
export are written into them.

| Target | Files | Where they go |
|---|---|---|
| IntuneRemediation | Detect-SccmToolkitDevice.ps1, and Remediate-SccmToolkitDevice.ps1 when repairs are named | Intune admin center > Devices > Manage devices > Scripts and remediations |
| ConfigMgrRunScript | SccmToolkit-Device.ps1 | Console > Software Library > Scripts (must be approved) |
| IntuneWin32 | SccmToolkit-Device.ps1, Install.cmd, README.txt | Wrap the folder with Microsoft's Win32 Content Prep Tool |
| ConfigMgrPackage | same folder | Content source of a package or application |
| GroupPolicy | SccmToolkit-Device.ps1, README.txt | A share; startup script or scheduled task |

Intune facts used (Microsoft Learn, read 2026-12-07): the repair file runs only when the detect file exits 1;
output is kept to 2,048 characters; files must be UTF-8. The detect file exits 1 when a check that has a named
repair reports Fail or Warning; with no repairs named, when any check reports Fail.
Source: https://learn.microsoft.com/intune/device-management/tools/deploy-remediations

Run Scripts facts used: parameters may be integer, string or list; a script must be approved before it runs.
Source: https://learn.microsoft.com/intune/configmgr/apps/deploy-use/create-deploy-scripts

## Decided by the maintainer (2026-12-07)

- A second module plus a generated single file.
- Settings live only in the block at the top of the script. The optional JSON settings file of the first version
  was removed at the maintainer's request (2026-12-07).
- Repairs must be named; an export command writes files for a named delivery route and asks when none is given.
- Client removal in three forms: report, supported uninstall with verification, leftover clean-up as separately
  named steps.
- `-Force`: a named repair runs even where its check is content; `-Force` alone runs nothing.
- Repairs are named on the command line, at export, or in the `Repair` line at the top of the script. The
  reference client-health tools switch repairs on in a settings file; this toolkit has no settings file.
- Local JSON and log always; file share and web post as options.
- Receiving end, four possibilities recorded; only the first is to be built now, the others may come later or
  from a contributor:
  1. No service: the file share plus a command that gathers the JSON files into one report (next to build).
  2. An Azure Function that writes to a storage table, protected by a key.
  3. A Log Analytics workspace through Microsoft's Logs Ingestion API, with workbooks for reporting.
  4. A web service on IIS with a SQL Server database, as the classic client-health tool has.
- Limits and verdicts below are accepted for now and are to be reviewed after the first real run.

## Accepted for now, to be reviewed after the first real run

| Choice | Value now |
|---|---|
| Limits | 10 days hardware inventory, 10 GB free disk (classic tool's), 30 days certificates (own) |
| Verdicts | as in the check table above |
| A named repair runs only when its check found the problem | yes |
| Detect file exit 1 rule | as written above |
| Log format | plain text lines, not the CMTrace format |
| Co-management bits 8, 32, 64, 128 | commonly published values; only 2, 4 and 16 confirmed on Microsoft Learn |
| Size limit of Run Scripts and Remediations files | Intune platform scripts: 200 KB (kept by a test); the other two: no limit found on Microsoft Learn |

## Sources and licence note

All code is new. Ideas for which things to check came from reading public client-health tools; no code was copied.
Each check's help names the Microsoft Learn page behind it.
