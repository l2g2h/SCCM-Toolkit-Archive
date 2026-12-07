# Status and roadmap

Last updated 2026-12-04, module version 0.10.0. Keep this page honest: it is the difference between "a check exists" and "a check is right".

## What is proven

- The module loads and every command has help, under PowerShell 7 (checked while writing) and, through the unit tests, under Windows PowerShell 5.1.
- The unit tests pass on Windows PowerShell 5.1 and PowerShell 7 (GitHub Actions). They prove each check's logic against made-up data.
- The saved-run, comparison and HTML report commands work on made-up data.
- The run script `Invoke-SccmAssessment.ps1` runs end to end on made-up data and writes its four files. Its `-Credential` path (a remote CIM session) has not been exercised.

## First live run: 2026-12-07

Run on the site server of Microsoft's lab kit (site version 2603, Windows PowerShell 5.1) as a Full Administrator. 32 of 33 checks ran; three were wrong and are corrected in 0.11.1 (see CHANGELOG). The raw data read beside the run showed that these names exist and return data on a real site: the role names `SMS Software Update Point`, `SMS Distribution Point`, `SMS Management Point`, `SMS Provider`; `SMS_Client_ComanagementState` with `ComgmtPolicyPresent`, `MDMEnrolled`, `HybridAADJoined`, `AADJoined`; the client push list `Reserved2`; the network access account list; discovery `SETTINGS`; `IsPXE`; `SMS_ADForest.ForestFQDN`; the tally interval; the operating system text "Server" and "Workstation"; `SMS_Admin.RoleNames` (returned by a query); `SMS_Collection.RefreshType` (returned by a query); the backup task name (in both `TaskName` and `ItemName`); `Win32_GroupUser` members. No check is marked Verified yet: that needs each result compared with the console. The lab has no tenant, so co-management policy names, workload values and the cloud management gateway role name remain unproven, and so does the meaning of `ENABLEKERBEROSCHECK` (the lab has the value 2).

## What is not proven

**Nothing has been run against a live Configuration Manager site.** Specifically unconfirmed:

| What | Used by | Where the name came from |
|---|---|---|
| Role name `SMS Software Update Point` | SCT.SUP.001 | General product knowledge |
| Role name `SMS Cloud Proxy Connector` | SCT.CLOUD.001 | General product knowledge |
| Role name `SMS Distribution Point`; properties `IsPXE`, `PXEPassword`, `SupportUnknownMachines` | SCT.SEC.001 | General product knowledge and what community tools read |
| `SMS_Client_ComanagementState` and its properties `ComgmtPolicyPresent`, `MDMEnrolled`, `HybridAADJoined`, `AADJoined` | SCT.COMGMT.005, SCT.JOIN.001 | What community tools read |
| Policy names `CoMgmtSettingsProd` / `CoMgmtSettings*`, and the XML layout inside | SCT.COMGMT.001, .002 | General product knowledge |
| Workload flag values 2, 4, 8, 16, 32, 64, 128 | SCT.COMGMT.002 | A Microsoft troubleshooting page; not checked against a site |
| `SETTINGS` = `Active`, `ENABLEKERBEROSCHECK` = 3 | SCT.CLIENT.001 | General product knowledge |
| Property list `Reserved2` | SCT.CLIENT.003 | What community tools read |
| Client component `Software Distribution`, list `Network Access User Names` | SCT.ACCT.001 | What community tools read |
| Discovery `SETTINGS` = `ACTIVE` | SCT.DISC.001 | General product knowledge |
| `SMS_ADForest.ForestFQDN` | SCT.SEC.004 | General product knowledge |
| Tally interval `0001128000100008` (since midnight) | SCT.OPS.001 | General product knowledge |
| Operating system text contains `Server` / `Workstation` | SCT.CLIENT.006 | General product knowledge |
| Whether `SMS_Admin.RoleNames` is returned by a query | SCT.SEC.003 | Unknown; the check handles both cases |
| Whether the task name is in `TaskName` or `ItemName` | SCT.SITE.002 | Unknown; the check accepts either |
| Whether `SMS_Collection.RefreshType` (documented as a lazy property) is returned by a query | SCT.COLL.001 | Microsoft's class reference; the check handles both cases |
| `PackageType = 0` selects only classic packages | SCT.REPL.010 | General product knowledge |
| `SMS_DeploymentSummary.FeatureType` numbers 1, 2, 5, 6, 7 | SCT.REPL.012 | General product knowledge |
| `SMS_DPGroupInfo` counters match the console's distribution point group status | SCT.OPS.005 | The class is documented; the meaning of the counters is assumed |
| How the skip handling behaves with a real "access denied" from WinRM (the error text, and how long a refused remote read takes) | SCT.SRV.001, SCT.SRV.002, `Test-SctAccess` | Unit tested with a made-up error only |
| The shape of `Win32_GroupUser.PartComponent` as CIM returns it (a reference with Domain and Name) | SCT.SRV.002 | General knowledge of CIM; the check falls back to the raw text |
| The lowest Configuration Manager role that can run everything | All | Intended: Read-only Analyst |

Also: checks SCT.SEC.002, SCT.SEC.003, SCT.OPS.002 and SCT.OPS.004 are marked `Documented` from memory of the Microsoft class reference; the pages were not re-opened when they were written. The Microsoft links in the checks were not all re-opened either.

## Held: wanted, but the setting names are not known

These need a live site to list the real names first (read-only), then they can be written:

- Heartbeat Discovery on or off
- Software-update-point-based client installation
- BitLocker management policies
- Enhanced HTTP enabled; HTTPS (PKI) only
- SMS Provider authentication level
- Secrets in collection variables and task sequence variables
- Content distribution failures for content sent to single distribution points (group status is covered by SCT.OPS.005)
- Client settings, configuration baselines and Microsoft Entra tenant records (class and property names need confirming)

## Roadmap

In rough order. Each item is decided with the maintainer before it is built.

**On-premises (this module)**

1. First live run in a lab (Microsoft's Windows 11 and Microsoft 365 deployment lab kit: Configuration Manager, a domain controller and clients, no tenant). Correct the unconfirmed checks from it.
2. The held checks above.
3. Skip handling is built (0.10.0) with the first two checks that read Windows on the site server. Next of this kind: the other site systems (not only the site server), SQL Server checks (a second kind of access), registry-based hardening settings.
4. The rest of the 42-item check list (Medium and Low items), and more site operations checks.
5. Site documentation export (a written description of the site, for the record before decommission).
6. Client health checks, written new from a check list.

**Microsoft 365 side (planned as a Maester pack, separate repository)**

7. Done 2026-12-04: what Maester already tests for Intune was read, and the gap written up with 23 proposed rows in [08-microsoft-365-pack-plan.md](08-microsoft-365-pack-plan.md).
8. All four groups are built (pack 0.2.0, twenty-two tests) with the run script `Invoke-CmMigrationPack.ps1`. Validated with Maester's checker, on every push by the test workflow, and run offline against made-up data; **not run against a tenant**. Not built: plan row 9 (co-management settings policy for Autopilot). Next: a combined view of both halves.

**Scripts that change things (separate from the assessment)**

9. Application migration to Intune Win32 apps, built on an MIT-licensed base.
10. Client removal and cleanup of Windows Update scan-source settings.

**Reporting**

11. A Word report, if wanted, through the shared exporter in the maintainer's Maester fork.

## How to move an item from "not proven" to "proven"

See "After the first live run" in [04-maintaining.md](04-maintaining.md#after-the-first-live-run). Remove the line from the table above in the same pull request that confirms or corrects the check.
