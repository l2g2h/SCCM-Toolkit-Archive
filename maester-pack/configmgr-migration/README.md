# Configuration Manager to Intune migration readiness (Maester pack)

The Microsoft 365 half of the SCCM-Toolkit assessment. The `SccmToolkit` module in this repository reads the on-premises site; this pack reads what Intune and Microsoft Entra ID see of the same devices. It is a pack for [Maester](https://github.com/maester365/maester) 3.0 or later and only reads.

Status: version 0.5.1. Thirty-one tests of Intune and Microsoft Entra ID (twenty-four new code, seven that run an existing Maester test) and fifty-six that show an imported site assessment (see "The imported site assessment" below). **Not yet run against a tenant.** Validated with Maester's own checker (`Test-MtPack`: valid, risk Low) and run offline against made-up devices.

## What it tests

One pack, one code (`CMMIG`), themes as number ranges:

| Range | Theme | State |
|---|---|---|
| 1xxx | Can Windows devices enroll | Built: 1001 to 1005 |
| 2xxx | Co-management as Intune sees it | Built: 2001 to 2004 |
| 3xxx | Join state | Built: 3001 to 3005 |
| 4xxx | Does Intune hold a replacement for what the site does | Built: 4001 to 4011 |

| Id | Test | Result | Pairs with on-premises check |
|---|---|---|---|
| MP.CMMIG.1001 | The MDM authority is Intune | Runs Maester's MT.1105 | |
| MP.CMMIG.1002 | Automatic MDM enrollment is switched on | Pass, Fail, or Investigate without `Policy.Read.All` | |
| MP.CMMIG.1003 | Enrollment restrictions do not block Windows | Pass, or Investigate with the restrictions | |
| MP.CMMIG.1004 | Device limit per user | Information: always passes | |
| MP.CMMIG.1005 | An Enrollment Status Page is configured | Pass or Fail | SCT.REPL.003 |
| MP.CMMIG.2001 | Windows devices in Intune, counted by who manages them | Information: always passes | SCT.COMGMT.005 |
| MP.CMMIG.2002 | Workloads Intune manages on co-managed devices, counted | Information: always passes | SCT.COMGMT.002 |
| MP.CMMIG.2003 | The Configuration Manager client is healthy on co-managed devices | Pass, or Investigate with the devices | SCT.CLIENT.002, SCT.OPS.001 |
| MP.CMMIG.2004 | Co-managed devices have synced with Intune recently (21 days) | Pass, or Investigate with the devices | |
| MP.CMMIG.2005 | Co-management settings policies for Autopilot devices, shown | Information: always passes (whether a missing policy should fail is open) | |
| MP.CMMIG.3001 | Windows devices in Microsoft Entra ID, counted by join type | Information: always passes | SCT.JOIN.001 |
| MP.CMMIG.3002 | Enabled Windows device objects are not stale (90 days) | Pass, or Investigate with counts | |
| MP.CMMIG.3003 | An assigned Intune policy turns on cloud Kerberos trust for Windows Hello for Business | Pass, or Investigate when none is found or assigned (Group Policy may be doing it) | Device check SCT.DEV.019 |
| MP.CMMIG.3004 | Users synchronised from Active Directory, counted | Information: always passes | |
| MP.CMMIG.3005 | No enabled Windows device is still hybrid joined | Pass, or Investigate with the count; Skipped with no devices | SCT.JOIN.001 |
| MP.CMMIG.4001 | Devices with no compliance policy are marked not compliant | Runs Maester's MT.1054 | |
| MP.CMMIG.4002 | A Windows compliance policy exists and is assigned | Pass or Fail | SCT.COMGMT.002 |
| MP.CMMIG.4003 | Windows configuration profiles, counted | Information: always passes | |
| MP.CMMIG.4004 | A Windows update ring exists and is assigned | Pass or Fail | SCT.SUP.001, SCT.SUP.002 |
| MP.CMMIG.4005 | Feature update policies do not reference unsupported builds | Runs Maester's MT.1102 | |
| MP.CMMIG.4006 | Win32 apps exist and are assigned | Pass or Fail | SCT.REPL.001, SCT.REPL.010 |
| MP.CMMIG.4007 | BitLocker is configured | Runs Maester's MT.1123 | |
| MP.CMMIG.4008 | Windows LAPS is configured | Runs Maester's MT.1177 | |
| MP.CMMIG.4009 | Attack surface reduction rules are configured | Runs Maester's MT.1178 | |
| MP.CMMIG.4010 | A Windows Autopilot deployment profile exists and is assigned | Pass or Fail | SCT.REPL.003 |
| MP.CMMIG.4011 | The device clean-up rule is configured | Runs Maester's MT.1053 | |
| MP.CMMIG.4012 | A Windows antivirus policy exists and is assigned | Pass or Fail | SCT.REPL.009 |
| MP.CMMIG.4013 | PowerShell scripts and Remediations, counted | Information: always passes | SCT.REPL.013 |
| MP.CMMIG.4014 | Group Policy objects have been imported into Group Policy analytics | Pass, or Investigate when none | |
| MP.CMMIG.4015 | Imported Group Policy objects with the share of settings Intune supports | Information: always passes; Skipped when none imported | SCT.REPL.004 |
| MP.CMMIG.4016 | Group Policy settings with no Intune equivalent, counted | Information: always passes; Skipped when none imported | |

**The rules behind the results** (decided by the maintainer):

- **Could not run = Investigate.** A missing permission, a failed read, or anything that went wrong in the script ends as Investigate with the reason. The test says nothing about the tenant, so it neither passes nor fails. This includes a reused Maester test that Maester itself skipped.
- **Ran and nothing configured = Failed.** No assigned Windows compliance policy, no update ring, no Autopilot profile and so on.
- *Assigned* means at least one include assignment: All users, All devices or a group. An exclusion alone does not count. The result always says which.
- The seven tests that run an existing Maester test show Maester's own verdict when it ran.
- Checked on every push since 2026-12-08 by `tests/IntunePack.OfflineRun.ps1`: the whole pack runs inside Maester against made-up Graph answers (a configured tenant, an empty one, and one where every read is refused). That proves the plumbing and the verdict rules above; it does not prove any test against a real tenant.
- Fixed in 0.4.0: a test with nothing to judge now really ends as Skipped. Before, the skip was caught by the test's own error handling and shown as Investigate ("could not run").
- Not yet decided (0.4.0): whether a missing co-management settings policy (2005) should fail; whether hybrid joined devices (3005) are Investigate or Failed; a pass mark for Group Policy support (4015).
- Not yet decided: tests that ran and found *devices or settings with a problem* (2003 broken clients, 2004 devices not syncing, 3002 stale objects, 1003 a restriction that blocks Windows) currently end as Investigate; tests with nothing to judge (no co-managed devices) are Skipped; count rows pass with severity Info.

Each test has a page beside it (`tests\Test.MP.CMMIG.<n>.md`) that says what it shows, why it matters for a migration, and what to do. Maester puts that text in its report.

The full plan, with the rows still to build, is in [docs/08-microsoft-365-pack-plan.md](../../docs/08-microsoft-365-pack-plan.md).

## The imported site assessment (tests 9001 and up)

The `SccmToolkit` module assesses the on-premises site and writes `results.json`. Tests `MP.CMMIG.9001` onwards, one for each site check, show those results as Maester rows, so the site and the tenant appear in one Maester result set. They do **not** connect to the site; they read the file. (One pack with one code was the maintainer's choice on 2026-12-08; a draft second pack existed for one day and is gone.) A later version may read the site live through a Maester connector; that needs the site module on the PowerShell Gallery and is on the roadmap ([docs/07](../../docs/07-status-and-roadmap.md)).

Where the file is: give `-SiteResultsPath` to the run script, or set `ConfigMgrSite.ResultsPath` under `GlobalSettings` in `maester-config.json`, or copy `results.json` into the folder you run from. With no file, these 56 rows end as Investigate ("could not run") and say why.

How the toolkit's words appear in Maester (maintainer's decision 2026-12-08, "use Maester's system fully"; **a review item after the first live runs**):

| Toolkit status | Maester result | Notes |
|---|---|---|
| Pass | Passed | |
| Fail | Failed | Result text starts "Fail:" |
| Warning | Failed | Result text starts "Warning:". Both are decided findings; Maester keeps Investigate for what a person must decide |
| Info | Passed | Result text starts "Info:"; severity is the check's Priority (see below) |
| Investigate | Investigate | The toolkit could not judge or could not run the check |
| Skipped | Skipped | Nothing to judge |
| check not in the file | Skipped | An older toolkit version made the file |
| no results file | Investigate | The test could not run |

- **Severity** is the check's Priority (High, Medium, Low), written into each test so Maester's list of tests shows it before a run. A row that only informs therefore also carries its check's Priority, not Info: Maester does not let a test change a severity that is written in the test. The maintainer chose this on 2026-12-08 after seeing both ways.
- **UserImpact** (how much end users notice the fix) and **ImplementationCost** (the effort of the fix) are set for the 26 checks that can end in a finding. The maintainer chose each value on 2026-12-08; they are in the table at the top of `tools/Build-SctMaesterPack.ps1`. Checks that only inform have none.
- Each test carries the tags `ConfigMgrSite` and its check Id (for example `SCT.SITE.001`).
- A result shows the check's summary, when the assessment ran, the toolkit version, whether the check has been compared with the console, and its source link. The row's raw data is not shown.
- The results file names the site and can name servers and accounts. Keep it, and anything made from it, as carefully as the site itself.

These test files are **generated**; do not edit them. After adding or renaming a site check run `.\tools\Build-SctMaesterPack.ps1` and commit the result. Each check keeps its number for good (`tools/site-check-numbers.json`). `tests/SccmSitePack.Tests.ps1` fails until the pack matches the module, and `tests/SitePack.OfflineRun.ps1` runs the tests inside Maester against a made-up file and checks every line of the table above.

## Maester's own report

Maester writes its interactive HTML report only through `Invoke-Maester`, and that command loads a pack's helper functions only when the pack is **installed**. There are two ways to get there. Both are off unless you ask.

### The usual way for a Maester pack: install it, then run Maester

This is how every pack listed on [packs.maester.cloud](https://packs.maester.cloud) is used. It needs a published release of this repository. **Not yet tried: no release exists yet.**

```powershell
# Once per run folder. Shows what the pack can reach and asks before it installs.
$env:MAESTER_DISABLE_TELEMETRY = '1'      # leave out to let Maester count the install (see below)
Install-MtPack l2g2h/SCCM-Toolkit/maester-pack/configmgr-migration
# In the first 72 hours after a release, name the release and override the wait:
# Install-MtPack l2g2h/SCCM-Toolkit/maester-pack/configmgr-migration -Version v0.1.0-preview.1 -IncludeRecent

# Each run.
Connect-Maester -Service Graph -IncludePreview
Invoke-Maester -Pack CMMIG -SkipBuiltIn -DisableTelemetry
```

- A release must be 72 hours old before `Install-MtPack` takes it without `-IncludeRecent` (Maester's cooldown).
- `Install-MtPack` writes `maester-config.json` and `maester-packs.lock.json` to the folder you run from (or to `.maester` in your user profile) and copies the pack into Maester's pack store.
- Telemetry, from Maester's own help: installing from a public repository sends one anonymous event (the pack's source and commit and a random installation ID) unless `MAESTER_DISABLE_TELEMETRY` is `1`. `Invoke-Maester` sends start and end events unless `-DisableTelemetry` is given. Use both switches for a client tenant.
- To include a site assessment, put its `results.json` in the folder you run from, or set `ConfigMgrSite.ResultsPath` in `maester-config.json` under `GlobalSettings`.

### From a downloaded copy of this repository: `-MaesterReport`

```powershell
.\Invoke-CmMigrationPack.ps1 -MaesterReport
```

The run script installs the pack from this repository's folder into the folder you run from, runs it once through `Invoke-Maester -Pack CMMIG -SkipBuiltIn`, and writes Maester's report into a `maester` folder inside the run folder, next to its own `results.json`, `results.csv` and `summary.md`. It works with `-SiteOnly`, `-IntuneOnly` and `-SiteResultsPath`; with the first two, Maester's report lists the tests left out as "not run".

What it leaves behind: `maester-config.json` and `maester-packs.lock.json` in the folder you run from (both name the path of this repository on your computer; do not commit or share them), and a copy of the pack under `.maester\packs` in your user profile. Nothing is sent anywhere: a local folder is not reported by `Install-MtPack`, and the script switches Maester's telemetry off for the run.

Tried with made-up data only (the workflow runs it on Windows with PowerShell 7 on every pull request: `tests\MaesterReport.OfflineRun.ps1`). Not yet tried against a tenant or in Windows PowerShell 5.1.

## Run it

From the repository folder, one command:

```powershell
.\Invoke-CmMigrationPack.ps1
```

Useful forms:

```powershell
# Tenant tests and an imported site assessment together
.\Invoke-CmMigrationPack.ps1 -SiteResultsPath .\Output\20261208-090000\results.json

# Only the Intune and Microsoft Entra tests: the site rows are left out
.\Invoke-CmMigrationPack.ps1 -IntuneOnly

# Only the imported site assessment: no sign-in, no tenant
.\Invoke-CmMigrationPack.ps1 -SiteOnly -SiteResultsPath .\Output\20261208-090000\results.json
```

It checks and installs the Graph module if missing, loads Maester, signs you in (not with `-SiteOnly`), runs the tests and writes `results.json`, `results.csv` and `summary.md` to `.\Output\<time stamp>\`. Each row holds `Id`, `Title`, `Result`, `Severity`, `Detail`, `Recommendation` (what to do: the "Remediation action" section of the test's page) and `Links` (its "Related links"); fields are added over time, not renamed. It never sends telemetry: it uses `Invoke-MtTest`, which has none. `Get-Help .\Invoke-CmMigrationPack.ps1 -Full` has the options.

By hand, in a session where Maester 3.0 is loaded and `Connect-Maester` has been run:

```powershell
Invoke-MtTest -Path .\maester-pack\configmgr-migration
```

## What it needs

- Maester 3.0 or later.
- Graph permissions, read only: `DeviceManagementManagedDevices.Read.All` (2xxx), `Device.Read.All` or `Directory.Read.All` (3xxx), `DeviceManagementServiceConfig.Read.All` (1003 to 1005, 4010), `DeviceManagementConfiguration.Read.All` (4002 to 4004), `DeviceManagementApps.Read.All` (4006), `Policy.Read.All` (1002 only; Investigate without it), `DeviceManagementScripts.Read.All` (4013), `Organization.Read.All` and `User.Read.All` (3004). Tests 3003, 4012 and 4014 to 4016 use `DeviceManagementConfiguration.Read.All`; 2005 uses `DeviceManagementServiceConfig.Read.All`; 3005 uses `Device.Read.All`.
- A tenant with Intune. Without co-managed devices, tests 2002 to 2004 are skipped with that reason.

## How it is built

| Path | What it is |
|---|---|
| `maester-pack.json` | The pack's manifest: Id `l2g2h.configmgr-migration`, code `CMMIG`, the permissions it reads with |
| `tests\suite.json` | The suite the tests belong to |
| `tests\Test.MP.CMMIG.<n>.ps1` | One test each: a function with a `[MaesterTest(...)]` attribute that returns true (passed), false (failed or investigate) or nothing (skipped) |
| `tests\Test.MP.CMMIG.<n>.md` | The description Maester shows for that test |
| `helpers\Get-CmMigrationManagedDevice.ps1` | The one read of Intune's Windows devices; all 2xxx tests use it |
| `helpers\Get-CmMigrationEntraDevice.ps1` | The one read of Entra's Windows device objects; all 3xxx tests use it |
| `helpers\Get-CmMigrationEnrollmentConfiguration.ps1` | The one read of Intune's enrollment configurations; the 1xxx tests use it |
| `helpers\Add-CmMigrationCouldNotRun.ps1` | Reports "could not run" as Investigate with the reason; every new-code test calls it from its catch |
| `helpers\Get-CmMigrationAssignment.ps1` | The "is it assigned, and to whom" rule, in one place |
| `helpers\Invoke-CmMigrationBuiltInTest.ps1` | Runs one of Maester's own tests and reports its outcome as this pack's row |
| `helpers\Get-CmMigrationManagementKind.ps1` | Sorts Intune's `managementAgent` into co-managed, tenant-attached only, Intune only, other |
| `helpers\Get-CmMigrationLimit.ps1` | The pack's limits (21 and 90 days), in one place |

Rules Maester's checker enforces, learned the hard way in the maintainer's other pack: no code at the top level of any file in the pack folder (functions only), and no computed imports. That is why the run script sits outside this folder.

## Adding a test

1. Pick the next free number in the theme's range. Never reuse or renumber an Id.
2. Copy an existing `.ps1` and `.md` pair. Keep the attribute block; change Id, Title, Feature, Area, Severity.
3. Read tenant data through a helper, with `Invoke-MtGraphRequest`, so Maester's cache and paging are used. Add the Graph permission to `maester-pack.json` if it is new.
4. Wrap the work in `try { } catch { Add-CmMigrationCouldNotRun -ErrorRecord $_ -Hint '...'; return $false }` so a failed read ends as Investigate. End every other path with `Add-MtTestResultDetail` and a return value: return true for a pass, false with a plain `-Result` when the test ran and found nothing configured (Failed). Information rows use Severity `Info` and always return true. Use `-SkippedBecause Custom` only when there is nothing to judge.
5. Check the pack: `Test-MtPack .\maester-pack\configmgr-migration` must say valid.
6. Update the tables above and in `docs/08-microsoft-365-pack-plan.md`, and add a line to `CHANGELOG.md`.

## Not verified

- Anything against a real tenant.
- That `configurationManagerClientHealthState` is filled when Intune devices are listed (it is a beta property). If it is not, test 2003 shows every device as "unknown".
- The exact set of `managementAgent` values a tenant returns. Unrecognised values are counted under "Other".
- The Graph shapes the 1xxx and 4xxx tests read (enrollment restrictions, Enrollment Status Page, compliance policies, update rings, Win32 apps, Autopilot profiles) are from general knowledge of Microsoft Graph and from what the reference tools read; only the automatic enrollment policy was confirmed on Microsoft Learn.
- That the standard `Connect-Maester` sign-in already asks for the pack's permissions. The run script warns when the session lacks them.

## Licence

MIT. See [LICENSE](LICENSE).
