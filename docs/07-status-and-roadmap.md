# Status and roadmap

Last updated 2026-12-07, module version 0.12.0. Keep this page honest: it is the difference between "a check exists" and "a check is right".

## What is proven

- The module loads and every command has help, under PowerShell 7 (checked while writing) and, through the unit tests, under Windows PowerShell 5.1.
- The unit tests pass on Windows PowerShell 5.1 and PowerShell 7 (GitHub Actions). They prove each check's logic against made-up data.
- The saved-run, comparison and HTML report commands work on made-up data.
- The run script `Invoke-SccmAssessment.ps1` runs end to end on made-up data and writes its four files. Its `-Credential` path (a remote CIM session) has not been exercised.

## First live run: 2026-12-07

Run on the site server of Microsoft's lab kit (site version 2603, Windows PowerShell 5.1) as a Full Administrator. 32 of 33 checks ran; three were wrong and are corrected in 0.11.1 (see CHANGELOG). The raw data read beside the run showed that these names exist and return data on a real site: the role names `SMS Software Update Point`, `SMS Distribution Point`, `SMS Management Point`, `SMS Provider`; `SMS_Client_ComanagementState` with `ComgmtPolicyPresent`, `MDMEnrolled`, `HybridAADJoined`, `AADJoined`; the client push list `Reserved2`; the network access account list; discovery `SETTINGS`; `IsPXE`; `SMS_ADForest.ForestFQDN`; the tally interval; the operating system text "Server" and "Workstation"; `SMS_Admin.RoleNames` (returned by a query); `SMS_Collection.RefreshType` (returned by a query); the backup task name (in both `TaskName` and `ItemName`); `Win32_GroupUser` members. No check is marked Verified yet: that needs each result compared with the console. The lab has no tenant, so co-management policy names, workload values and the cloud management gateway role name remain unproven, and so does the meaning of `ENABLEKERBEROSCHECK` (the lab has the value 2).

## Second pass on the same site: 2026-12-07

A read-only snapshot of the site (`tools/Export-SctSiteSnapshot.ps1`) gave the real setting names, and 0.12.0 was written from them:

- **Verified against the console (2603)**: SCT.OPS.001 (one critical and eight warning components, the same ones) and SCT.CLOUD.004 (the value 1248 = HTTPS or EHTTP, revocation list check on, PKI client certificate off), SCT.CLIENT.001 (automatic push ticked, NTLM fallback not ticked) and SCT.CLIENT.003 (the one push account).
- **Corrected by that comparison**: SCT.CLIENT.001 read the NTLM fallback value the wrong way round. 3 means fallback is allowed and 2 means it is not; the check had treated 3 as Kerberos-only and so reported fallback as allowed on a site where it is off.
- **Corrected**: SCT.DISC.001 read Network Discovery from the wrong property (it has `Discovery Enabled`, not `SETTINGS`) and now includes Heartbeat Discovery (`SMS_SCI_ClientConfig`, item `Client Properties`, property `Enable Heartbeat DDR`).
- **New, as fact rows (Info) until the maintainer decides their verdicts**: SCT.CLOUD.004, SCT.CLIENT.004, SCT.ACCT.002, SCT.SUP.003, SCT.JOIN.002, SCT.SITE.003.
- **New from the agreed check list, also as fact rows**: SCT.CLIENT.005, SCT.CLIENT.007, SCT.INV.001, SCT.INV.002, SCT.INV.005, SCT.REPL.004, SCT.REPL.007, SCT.REPL.008, SCT.REPL.011, SCT.CLOUD.003, and then SCT.INV.003, SCT.REPL.006, SCT.REPL.009. Several of them (REPL.004, REPL.008, CLOUD.003 and three of the four counts in REPL.011) read classes that hold no row in the lab, so only their names are confirmed.
- **Known mismatch, not changed**: three checks built before 0.12.0 carry Ids that the check list gives to something else or does not have (SCT.REPL.010 is packages in the module and Run Scripts in the list, where packages are SCT.REPL.002; SCT.REPL.012 and the BG, COLL, SRV, OPS and SEC areas are not in the list). Renaming Ids changes saved runs, so it waits for the maintainer.
- **Two faults in the snapshot tool itself**, both fixed: values in the name-and-value rows of file 07 were not hidden by the setting's name (certificate hashes were written out), and classes with no row or one row showed "FAILED" instead of a count.
- **Learned, not yet used**: `SMS_BitlockerManagementSettings` throws when listed in full (it needs a narrower query); `SMS_MaintenanceWindow`, `SMS_CMUpdatePackages`, `SMS_StatusMessageQuery` and `SMS_Script` are not class names on 2603 (the real ones are `SMS_ServiceWindow`, `SMS_CM_UpdatePackages`, `SMS_Scripts`); the SMS Provider role carries no properties; client components carry a `Flags` number whose meaning is not known.

## What is not proven

Rows were removed from this table on 2026-12-07 when a live 2603 site returned the name (see the two sections above). "Returned by a live site" is weaker than "verified": only checks in the module's verified table were compared with the console. Still unconfirmed:

| What | Used by | Where the name came from |
|---|---|---|
| Role name `SMS Cloud Proxy Connector` | SCT.CLOUD.001 | General product knowledge |
| Properties `PXEPassword`, `SupportUnknownMachines` (the lab has no PXE distribution point; the role name and `IsPXE` are confirmed) | SCT.SEC.001 | General product knowledge and what community tools read |
| Policy names `CoMgmtSettingsProd` / `CoMgmtSettings*`, and the XML layout inside | SCT.COMGMT.001, .002 | General product knowledge |
| Workload flag values 2, 4, 8, 16, 32, 64, 128 | SCT.COMGMT.002 | A Microsoft troubleshooting page; not checked against a site |
| `PackageType = 0` selects only classic packages | SCT.REPL.010 | General product knowledge |
| `SMS_DeploymentSummary.FeatureType` numbers 1, 2, 5, 6, 7 | SCT.REPL.012 | General product knowledge |
| `SMS_DPGroupInfo` counters match the console's distribution point group status | SCT.OPS.005 | The class is documented; the meaning of the counters is assumed |
| How the skip handling behaves with a real "access denied" from WinRM (the error text, and how long a refused remote read takes) | SCT.SRV.001, SCT.SRV.002, `Test-SctAccess` | Unit tested with a made-up error only |
| The shape of `Win32_GroupUser.PartComponent` as CIM returns it (a reference with Domain and Name) | SCT.SRV.002 | General knowledge of CIM; the check falls back to the raw text |
| The lowest Configuration Manager role that can run everything | All | Intended: Read-only Analyst |

Also: checks SCT.SEC.002, SCT.SEC.003, SCT.OPS.002 and SCT.OPS.004 are marked `Documented` from memory of the Microsoft class reference; the pages were not re-opened when they were written. The Microsoft links in the checks were not all re-opened either.

## Held: wanted, but the setting names are not known

These need a live site to list the real names first (read-only), then they can be written:

- BitLocker management policies (the class throws when listed in full on 2603; needs a narrower query tried on a live site)
- SMS Provider authentication level (not in the site control data or the registry keys the snapshot read)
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
6. Client health checks: first version built as the device module, 16 checks and five opt-in repairs, not yet run on a real device: [10-device-checks.md](10-device-checks.md). The research behind it is in [09-device-side-plan.md](09-device-side-plan.md).

**Microsoft 365 side (planned as a Maester pack, separate repository)**

7. Done 2026-12-04: what Maester already tests for Intune was read, and the gap written up with 23 proposed rows in [08-microsoft-365-pack-plan.md](08-microsoft-365-pack-plan.md).
8. All four groups are built (pack 0.4.0, thirty-one tests) with the run script `Invoke-CmMigrationPack.ps1`. Validated with Maester's checker, on every push by the test workflow, and run offline against made-up data; **not run against a tenant**. Next: a combined view of both halves.

**Scripts that change things (separate from the assessment)**

9. Application migration to Intune Win32 apps, built on an MIT-licensed base.
10. Client removal and cleanup of Windows Update scan-source settings. Researched, not built: [09-device-side-plan.md](09-device-side-plan.md).

**Reporting**

11. A Word report, if wanted, through the shared exporter in the maintainer's Maester fork.
12. Site results inside Maester. Built 2026-12-08: the Maester pack `maester-pack/configmgr-migration` (0.5.0) shows an imported `results.json` as tests `MP.CMMIG.9001` onwards, generated from the module's check list (`tools/Build-SctMaesterPack.ps1`), with Maester's severity, user impact and cost ratings. One pack, one code, by the maintainer's decision. Not run with a real site's results. Still to come:
    - **Review after the first live runs** (maintainer, 2026-12-08): how the toolkit's status words, priorities and fix ratings map onto Maester's is to be dialled in once real results have been seen.
    - Maester's own HTML report for the pack: built as an opt-in (`Invoke-CmMigrationPack.ps1 -MaesterReport`, installs the pack from the local folder into the run folder; telemetry off) and documented for the usual install-from-a-release route in the pack's README. Proven with made-up data only; the release route is untried until a release exists.
    - A live connector, so Maester reads the site itself. This needs the site module to be installable where Maester runs, which means publishing it to the PowerShell Gallery. The Gallery is free; it needs an account, an API key and a manifest with a version, description, author and licence link; no code-signing certificate is required. The maintainer publishes; the key is never stored in this repository.
    - Listing the pack on the Maester Packs index (a repository admin signs in at packs.maester.cloud and picks the pack folder; it needs a GitHub release).
13. Reports for three scenarios (site alone, site and Intune while co-managed, Intune alone after the move). First version built 2026-12-08: `Export-SccmReportSet.ps1 -Scenario`, the new Intune page, `-IntuneOnly` on the pack's run script. **To be looked at again as more runs are done** (maintainer, 2026-12-08); the twelve design points are in [docs/17](17-report-scenarios.md).
14. To check once real runs exist (maintainer, 2026-12-09): can Intune itself show that the Configuration Manager client is still installed on a device (for example through the managed device's management agent or client health fields), so the "client still installed" line of the "Left behind" section does not depend on the device module. Today the line is read from device check SCT.DEV.017 and says "Not checked" without device results. The "what to do" texts for the 26 site checks that can end in a finding were reviewed and set by the maintainer on 2026-12-09 (shown in the Word document, the HTML findings page and the imported tests' pages).
15. Full site documentation as the starting point of a migration (maintainer, 2026-12-09). First version built 2026-12-10: `Get-SctSiteInventory`, `Export-SctSiteInventory`, 30 listings in the four groups, written by the assessment run unless `-NoDocumentation` ([18-site-documentation.md](18-site-documentation.md)). **No listing has been read from a live site**: each class and property name is to be confirmed on the first real run. Still to build: task sequence steps, collection membership rules, the value of each client setting, maintenance window schedules, discovery method settings, the content of configuration items and endpoint protection policies; and a Word version.

## How to move an item from "not proven" to "proven"

See "After the first live run" in [04-maintaining.md](04-maintaining.md#after-the-first-live-run). Remove the line from the table above in the same pull request that confirms or corrects the check.
