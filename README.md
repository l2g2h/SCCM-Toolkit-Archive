# SCCM-Toolkit

Read-only assessment checks for a Microsoft Configuration Manager site, for projects that move to co-management or to Intune only.

Status: first trial. Fifty-five checks. Unit tested with made-up data and run once on a live lab site (2603); five checks are verified against the console so far.

**Microsoft 365 half:** a Maester pack in [maester-pack/configmgr-migration](maester-pack/configmgr-migration/README.md) reads what Intune and Microsoft Entra ID see of the same devices (thirty-one tests; run with `.\Invoke-CmMigrationPack.ps1`). The same pack can also show this site assessment's results as Maester rows (fifty-six imported tests; `-SiteResultsPath`), so both halves appear in one place.

**Documentation:** start at [docs/README.md](docs/README.md). It covers what this is and why, how to run it and read the output, every check, how to maintain and extend it, the design decisions, the licence rules, and what is and is not verified. Every command also has built-in help: `Get-Help Invoke-SctAssessment -Full`.

## On the device: checks, repairs and client removal

A second module, `src/SccmToolkit.Device`, runs on a Windows PC: 17 read-only checks (client health,
co-management, join state, certificates, readiness to remove the client), five repairs, and removal of the
Configuration Manager client with Microsoft's supported uninstall. **A repair or a removal runs only when it is
named**; checks never change anything. One command writes ready-to-deploy files for Intune Remediations, an
Intune Win32 app, Configuration Manager Run Scripts or a package, or Group Policy, and another gathers the
results of many devices into one report. Not yet run on a real device.

- Reports for a customer in one folder: `.\Export-SccmReportSet.ps1 -ResultPath <results.json>` (see [docs/02-using.md](docs/02-using.md)); a Word document: [docs/13-word-export.md](docs/13-word-export.md).
- New here: [docs/11-walkthrough.md](docs/11-walkthrough.md) (start to finish, with click paths).
- Reference: [docs/10-device-checks.md](docs/10-device-checks.md).
- Testing in a lab: [docs/12-lab-test-plan.md](docs/12-lab-test-plan.md).

```powershell
Import-Module .\src\SccmToolkit.Device\SccmToolkit.Device.psd1 -Force
Invoke-SctDeviceCheck | Format-Table Id, Priority, Status, Summary -Wrap
```

## What it does (site module)

Each check is a PowerShell function that reads the SMS Provider over CIM and returns one result row. Nothing is changed on the site.

| Id | Check | What it reads |
|---|---|---|
| SCT.SITE.001 | Site version is in support | `SMS_Site` version and build, compared with Microsoft's support end dates |
| SCT.COMGMT.001 | Co-management is configured | Co-management configuration policies and whether they are assigned |
| SCT.CLIENT.001 | Automatic client push is off | Client push and NTLM fallback settings in the site control data |
| SCT.CLIENT.002 | Inactive clients are within the limit | Client summary for All Systems |
| SCT.CLIENT.006 | Servers and workstations among clients | Operating system of each client record |
| SCT.SITE.002 | Site backup task is enabled | The built-in backup maintenance task |
| SCT.SUP.001 | Software update points in use | Site system roles |
| SCT.REPL.001 | Applications to replace | Applications and whether they are deployed, retired or superseded |
| SCT.REPL.003 | Task sequences to replace | Task sequences and whether they use a boot image |
| SCT.CLIENT.003 | Client push installation accounts | Site control data (undocumented) |
| SCT.ACCT.001 | Network access accounts | Site control data (undocumented) |
| SCT.DISC.001 | Discovery methods that are enabled | Site control data (undocumented); Heartbeat Discovery not covered |
| SCT.COMGMT.002 | Co-management workloads on Intune | Production co-management policy (undocumented layout) |
| SCT.COMGMT.005 | Clients enrolled in Intune | Co-management state per client (undocumented) |
| SCT.JOIN.001 | Device join state | Co-management state per client (undocumented) |
| SCT.CLOUD.001 | Cloud management gateway in use | Site system roles |
| SCT.SEC.001 | PXE distribution points have a password | Distribution point settings (undocumented) |
| SCT.SEC.002 | Boot images have command support off | Boot images |
| SCT.SEC.003 | Administrative users | Administrative users and their roles |
| SCT.SEC.004 | Forests managed by the hierarchy | Forest records (unconfirmed) |
| SCT.OPS.001 | Site components are healthy | Component status since midnight |
| SCT.OPS.002 | Site system roles are healthy | Site system status |
| SCT.OPS.003 | Software update synchronization succeeds | Synchronization status |
| SCT.OPS.004 | Boundaries belong to a boundary group | Boundaries |
| SCT.BG.001 | Boundary groups have boundaries and site systems | SMS_BoundaryGroup |
| SCT.COLL.001 | Incrementally updated collections are within the limit | SMS_Collection |
| SCT.COLL.002 | Collections that carry variables | SMS_Collection |
| SCT.SUP.002 | Automatic deployment rules | SMS_AutoDeployment |
| SCT.REPL.010 | Packages to replace | SMS_Package |
| SCT.REPL.012 | Deployments by type | SMS_DeploymentSummary |
| SCT.OPS.005 | Content is distributed without errors | SMS_DPGroupInfo |
| SCT.SRV.001 | Site server disks have free space | Windows on the site server (Investigate without access) |
| SCT.SRV.002 | Local administrators of the site server | Windows on the site server (Investigate without access) |

## Requirements

- Windows PowerShell 5.1 or PowerShell 7.
- A Configuration Manager role that can read the site (Read-only Analyst is the intent; lowest working role not yet confirmed).
- Run on the site server, or on any Windows machine that can reach the SMS Provider.
- Pester 5 only if you want the Pester run. The checks themselves need nothing installed.

## Run it

One command, on the site server; results go to `.\Output\<time stamp>\`:

```powershell
.\Invoke-SccmAssessment.ps1
```

Or by hand:

```powershell
Import-Module .\src\SccmToolkit\SccmToolkit.psd1
Invoke-SctAssessment -SiteServer cm01.contoso.com | Format-Table Id, Status, Summary -AutoSize
```

As Pester tests:

```powershell
$container = New-PesterContainer -Path .\checks\Site.Assessment.Tests.ps1 -Data @{ SiteServer = 'cm01.contoso.com' }
Invoke-Pester -Container $container -Output Detailed
```

## Keep, report and compare a run

```powershell
$results = Invoke-SctAssessment -SiteServer cm01.contoso.com
$results | Export-SctResult -Path .\run-1.json
$results | Export-SctHtmlReport -Path .\assessment.html -Title 'Assessment'
Compare-SctResult -Reference (Import-SctResult .\run-1.json) -Difference (Import-SctResult .\run-2.json)
```

Saved runs and the HTML page hold server names and site codes. Keep them out of public places.

## Result row

`Id`, `Name`, `Area`, `Priority` (High, Medium, Low), `Status` (Pass, Warning, Fail, Info, Investigate, Skipped), `Summary`, `SiteCode`, `Source` (the Microsoft Learn page behind the check), `DataSource` (Documented or Undocumented), `Verified` and `VerifiedOn` (confirmed on a live site; none are yet), `Data`, `CheckedAt`.

`Get-SctCheck` lists every check with its priority. A check marked `Undocumented` reads site settings that Microsoft does not document; treat its result as unconfirmed until it has been compared with the console on a live site.

## Known gaps

- The four co-management and cloud checks return little until a tenant is connected to the site, and the layout of the co-management policy they read is unconfirmed.
- Heartbeat Discovery, update-point-based client installation and BitLocker management are not checked yet.
- The client push property names (`SETTINGS`, `ENABLEKERBEROSCHECK`) are not documented by Microsoft; they need confirming against a live site.
- The inactive-client limit (10%) is this toolkit's convention, not a Microsoft limit.
- The support date table is a copy of Microsoft's list and needs a new row for each new version.

## Tests

```powershell
Invoke-Pester -Path .\tests
```

Unit tests replace every site read with made-up Contoso data. GitHub Actions runs them on Windows PowerShell 5.1 and PowerShell 7.

## Privacy

Results contain server names and site codes. Keep result files out of this repository and out of issues and pull requests.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## Licence

MIT. See [LICENSE](LICENSE).
