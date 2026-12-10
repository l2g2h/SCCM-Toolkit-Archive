# Changelog

Newest first. Versions follow `ModuleVersion` in `src/SccmToolkit/SccmToolkit.psd1`. Checks marked verified are listed in `docs/07-status-and-roadmap.md`.

## Site documentation, first version: site module 0.18.0, pack 0.5.4 (unreleased, not yet read from a live site)

- New `Get-SctSiteInventory` and `Export-SctSiteInventory`: the site listed object by object, 30 listings in four groups
  (what must be rebuilt in Intune; who gets what; Windows updates; the site itself). A front page, a page per group, and
  a CSV (the page's columns) and a JSON file (every property read) per listing. Read-only. See
  `docs/18-site-documentation.md`.
- `Invoke-SccmAssessment.ps1` writes it into `<run folder>\documentation` on every run; `-NoDocumentation` leaves it
  out (maintainer's choices).
- A listing that cannot be read says why and does not stop the others; a column whose property the site lacks is
  named, not hidden. Every listing is unverified.
- Not listed yet: task sequence steps, collection membership rules, client setting values, maintenance window
  schedules, discovery settings.
- Pack 0.5.4: a banner image for the pack index (`assets/banner.png`). No test changed.

## What to do for site findings: site module 0.17.2, Word module 0.3.0, pack 0.5.3 (released as v0.1.0-preview.1)

- A "what to do" text for each of the 26 site checks
  that can end in Fail or Warning, written from the Microsoft pages the checks already cite, each ending with its
  link. Advice to weigh; the toolkit runs none of it.
- `Get-SctCheck` has a `WhatToDo` column. `Export-SctWordReport -WhatToDo <table>` adds a "What to do" column to "What
  needs attention" (Fail and Warning rows); `Export-SccmReportSet.ps1` passes it.
- Pack 0.5.2: the "Remediation action" of each imported site test page now holds that text, so Maester's report and
  the `Recommendation` field of the run script's rows carry it.
- All 26 texts were then reviewed and set by the maintainer, one check at a time (2026-12-09). They are
  written for a site that is being migrated or retired.
- **Fixed in 0.17.2, a fault of 0.17.1:** while the reviewed texts were being written into the module, three of them
  (CLIENT.001, CLIENT.003, CLIENT.004) were written over the entries of the *verified* table instead of the advice
  table. In 0.17.1 those three checks therefore showed that advice text in the "Verified" column in place of the version
  2603, and kept their unreviewed draft as advice. Both tables are right again, and a test now pins the verified table
  to version numbers.
- Site module 0.17.1: the HTML findings page shows it under each Fail or Warning finding. Not in the saved results
  file: the text comes from the module at report time, so a wording change reaches old runs too.

## Intune report: left behind, what to do, Word: site module 0.16.0, Word module 0.2.0 (unreleased, not yet used on real results)

- **"What to do" per finding (Intune and Entra tests).** `Invoke-CmMigrationPack.ps1` writes two more fields on every row
  of `results.json` and `results.csv`: `Recommendation` (the "Remediation action" section of the test's own page) and
  `Links` (its "Related links"). The Intune page and the Word documents show it beside what was found. The imported site
  rows carry only a pointer to the check reference: a "what to do" per site check is not written yet.
- **"Left behind"** (maintainer's choice of lines, 2026-12-09): new `Get-SctLeftBehind` and `Export-SctIntuneReport
  -IncludeLeftBehind [-DeviceResultPath]`. Five lines, each Done, Still to do, Could not tell or Not checked: devices
  still tied to the site, devices still hybrid joined, users still synchronised, Group Policy not carried over,
  Configuration Manager client still installed (from device results). No new read of the tenant: the numbers come from
  the wording of tests 2001, 3004, 3005, 4014 and 4016, which a unit test pins.
- **Word.** New `Export-SctIntuneWordReport` (Intune.docx: cover, counts, left behind, what needs attention with what to
  do, every test by theme). `Export-SctWordReport -PackResultPath` adds the Intune tests that need attention to the site
  document.
- `Export-SccmReportSet.ps1`: scenario Intune now writes the "Left behind" section and `Intune.docx` (unless `-NoWord`);
  scenario CoManagement puts the Intune findings into `Assessment.docx`.
- Pack README: the install command right after a release needs `-Version <tag> -IncludeRecent` (seen with another pack
  of the same maintainer on 2026-12-09).

## Reports for three scenarios: site module 0.15.0, pack 0.5.1 (unreleased, not yet used on real results)

- `Export-SccmReportSet.ps1 -Scenario Site | CoManagement | Intune` (picked from the files given when left out).
  The Intune scenario needs no site at all.
- New `Export-SctIntuneReport`: one HTML page of the pack's Intune and Microsoft Entra results, findings first,
  then every test under its theme.
- Pack run script: `-IntuneOnly` runs the 31 Intune and Entra tests and leaves the imported site tests out.
- Pack 0.5.1: the imported site tests carry their severity in the test itself (the check's priority), so
  Maester's list of tests shows it before a run. A row that only informs therefore also shows that priority.
- Pack run script: `-MaesterReport` (off unless given; maintainer's decision) also writes Maester's own HTML
  report. It installs the pack from the local folder into the run folder and runs it once through
  `Invoke-Maester`; telemetry is off for the run. The pack README also gives the usual route for a Maester
  pack (install from a release, then `Invoke-Maester -Pack CMMIG`), untried until a release exists.
  New offline check in the workflow: `tests/MaesterReport.OfflineRun.ps1`.
- `docs/17-report-scenarios.md`: the scenarios and twelve points to look at again after more runs. Roadmap
  item 13.
- Removed from the repository on the maintainer's instruction: the page that reviewed other Maester packs
  (`docs/16`). Notes of that kind are kept outside the repository.

## Pack 0.5.0: one pack; site module 0.14.2 (unreleased, not yet run against a tenant or with a real site's results)

- **One pack, one code** (maintainer's decision): the draft second pack `maester-pack/configmgr-site` is gone. Its
  56 imported site assessment tests are now `MP.CMMIG.9001` onwards in `maester-pack/configmgr-migration`. Each
  site check keeps its number for good (`tools/site-check-numbers.json`).
- **Fix ratings**: the 26 site checks that can end in a finding carry Maester's UserImpact and ImplementationCost,
  each value set by the maintainer.
- Run script: `-SiteResultsPath <results.json>` gives the imported tests their file; `-SiteOnly` runs only them,
  with no sign-in. Maester's own HTML report: see `-MaesterReport` in the entry above.
- Site module 0.14.2: the combined page leaves out the pack's imported site rows, which it already shows from the
  site's own results file.

## Device module 0.4.0 (unreleased, not yet run on a real device)

- Four checks from the classic client-health list, chosen by the maintainer: `SCT.DEV.020` Windows restarted
  recently (7 days), `021` no device has a driver problem, `022` client log files are large enough (4,096 KB),
  `023` Windows Update scanned recently (30 days). 23 checks. The limits are in the DEFAULTS block.
- Three repairs, each only when named: `ClientLogSize`, and for a scan that is too old `UpdateScanPolicyFile`
  (domain-joined devices only, keeps a copy) and `UpdateScanPolicyFileAnyDevice` (the classic tool's form). Both
  delete the computer's local Group Policy file; read docs/10 before naming either.

## Word module 0.1.1 (unreleased)

- **Fixed**: `Export-SctWordReport -ResultPath <results.json>` took the file itself for a result row and wrote a
  document with no findings. It now reads the rows under `Results`, as the run script writes them. Giving rows
  with `-Result` always worked, which is why the tests missed it; a test now uses a file.
- The Word writer was copied again from its source at commit e413719, which took in the two fixes this copy had
  made by hand. The copy now differs from the source only by the byte order mark.

## Site pack for Maester 0.1.1 (unreleased draft)

- **Fixed**: an Info row showed the check's priority as its severity instead of Info. Maester prefers the severity
  in a test's attribute to the one a test reports, so the generated tests no longer carry one; the helper sets it
  when the test runs.
- `tests/SitePack.OfflineRun.ps1`: runs the pack inside Maester against a made-up results file and checks the
  mapping of every status. It found the fault above. The workflow runs it on every push.
- `tests/IntunePack.OfflineRun.ps1` with made-up Graph answers in `tests/data/intune-pack`: runs the Intune pack
  inside Maester three times (a configured tenant, an empty one, every read refused) and checks that nothing ends
  as an error, that nothing to judge is Skipped, and that an unreadable tenant is Investigate. In the workflow.

## Site pack for Maester 0.1.0 (unreleased draft)

- New pack `maester-pack/configmgr-site`: shows a site assessment's `results.json` as 56 Maester tests, one per
  site check. It reads the file and does not connect to the site. Fail and Warning both show as Failed with the
  original word first; Info passes with severity Info; severity is the check's Priority.
- The test files are generated by `tools/Build-SctMaesterPack.ps1` from the module's check list; a unit test fails
  when the pack and the module are out of step. The workflow validates both packs.
- Provisional choices are listed at the end of the pack's README.

## Pack 0.4.0 and site module 0.14.1 (unreleased, not yet run against a tenant)

- Eight new pack tests: `MP.CMMIG.2005` (co-management settings policies for Autopilot, information), `3004` (users
  synchronised from Active Directory, information), `3005` (no enabled Windows device is still hybrid joined),
  `4012` (a Windows antivirus policy is assigned), `4013` (scripts and Remediations, information), and three that
  read Intune's Group Policy analytics: `4014` (anything imported), `4015` (share supported per object,
  information), `4016` (settings with no equivalent, information). 31 tests.
- New Graph permissions, read only: `DeviceManagementScripts.Read.All`, `Organization.Read.All`, `User.Read.All`.
- **Fixed**: a pack test with nothing to judge ended as Investigate ("could not run") instead of Skipped, because
  the skip was caught by the test's own error handling. Affected 2003, 2004 and 3002 on a tenant with no
  co-managed or no Windows devices.
- Site module 0.14.1: three more pairs on the combined page (antivirus, scripts, configuration and Group Policy)
  and test 3005 beside the join state.

## Cloud Kerberos trust: device module 0.3.0 and pack 0.3.0 (unreleased, not yet run on a device or a tenant)

- Device check `SCT.DEV.019` (cloud Kerberos trust tickets): reads `AzureAdPrt`, `CloudTgt` and `OnPremTgt` from
  `dsregcmd /status`. Report only. 19 checks.
- Pack test `MP.CMMIG.3003`: an assigned settings catalog policy or custom profile turns on "Use Cloud Trust For On
  Prem Auth". Investigate when none is found, because Group Policy can set it and is not visible to Graph.

## Report set (unreleased draft)

- `Export-SccmReportSet.ps1`: one command that builds a folder of reports from a run: a summary page linking the
  findings, the site documentation, the Word document and, when their data is given, the combined page and the
  device report.

## Word module 0.1.0 (unreleased draft)

- New module `src/SccmToolkit.Word`: `Export-SctWordReport` writes the assessment (and optionally device results)
  as one Word document. The low-level writer is a vendored copy from `l2g2h/maester-secure-score` (MIT); the copy's
  header names the source commit. Documentation: `docs/13-word-export.md`.

## Device module 0.2.0 (unreleased, not yet run on a real device)

- **Removed, maintainer's decision 2026-12-07**: the optional JSON settings file (`-SettingsPath` on the run and
  export commands). Every limit and path is set in the DEFAULTS block at the top of the script; exported files
  carry that block as it is at export.
- `SCT.DEV.015` now warns on a partial scan source configuration and on a missing primary switch (Microsoft's two
  documented pitfalls). New pages: `docs/14-update-scan-source.md`, `docs/15-engagement-checklist.md`. Issue and
  pull request templates; CONTRIBUTING covers the device and Word modules.
- From the classic client-health list: check `SCT.DEV.018` (DNS points to this computer), the cache size verdict
  and repair `ClientCacheSize` (setting `ClientCacheSizeMB`), and the change `RefreshComplianceState`. 18 checks.
- `ReinstallClient` (only when named): runs `ccmsetup.exe` when the client is missing, its service is not running,
  or it is below `MinimumClientVersion`. New settings `ClientSetupPath`, `ClientManagementPoint`,
  `ClientInstallProperty`, `InstallTimeoutMinutes`. Cannot be named together with `RemoveClient`.

## 0.14.0 (2026-12-07)

The two exports below are drafts for the maintainer to try; the choices made in them are listed in `docs/05-decisions.md` and may change.

- **Changed, maintainer's decision 2026-12-07**: a check the account lacks access for is now `Investigate` with a
  summary that starts "Could not run:", the same word the Maester pack uses. `Skipped` is kept and now only means
  there is nothing to judge. Saved runs from before 0.14.0 still show `Skipped` for the two site server checks.
- New check SCT.REPL.013 `Test-SctRunScript`: scripts in the Run Scripts library (Info; not verified). 56 checks.
- Draft `Export-SctSiteDocumentation`: a description of the site (what is there, not what is wrong) as
  `site-documentation.json` and one self-contained `site-documentation.html`, built from the rows of a run.
- Draft `Export-SctVerificationSheet`: a Markdown worksheet for comparing a run with the console (finding, where to look, verified or not, a "Matches?" column). `Get-SctCheck` has a new column `Console` with the same paths, and every check has one.
- Draft `Export-SctApplicationInventory`: a read-only export of every application and deployment type (install and uninstall command lines, content source, detection method, install context) to CSV and JSON, as the worklist for repackaging into Intune. Not yet run against a site that has applications; the XML element names are from general knowledge of the format.

## Device module 0.1.0 (unreleased, not yet run on a real device)

- New module `src/SccmToolkit.Device`: 16 checks that run on a Windows device (`SCT.DEV.001` to `016`): client
  health, co-management, join state, certificates, readiness to remove the client.
- Five repairs (ClientService, WmiRepository, DependentService, HardwareInventory, ProvisioningMode). None runs
  unless named with `-Repair`; a settings file cannot switch one on; `-WhatIf` is honoured.
- `Export-SctDeviceScript` writes self-contained files for Intune Remediations, an Intune Win32 app, Configuration
  Manager Run Scripts, a Configuration Manager package, or Group Policy, holding only the repairs named.
- Results: local `results.json` and `device.log`; optional file share copy and https post, both off by default.
- `-Force` (run and export): the repairs that were named run on every device, not only where the check found the
  problem. `-Force` without `-Repair` runs nothing.
- Client removal, each step only when named: check `SCT.DEV.017` (report of leftovers), `RemoveClient` (the
  supported `ccmsetup.exe /uninstall` plus verification), and `RemoveClientFolders`, `RemoveClientRegistry`,
  `RemoveClientCertificates` (leftover clean-up, refused while the client is installed). 17 checks now.
- A `Repair` line in the DEFAULTS block at the top of the script names repairs for every run. A settings file
  still cannot.
- `Export-SctDeviceReport`: one HTML page and one CSV from a folder or share of device results files.
- Exported files are kept under Intune's 200 KB limit for platform scripts by a test.
- Documentation: `docs/10-device-checks.md` (reference), `docs/11-walkthrough.md` (start to finish),
  `docs/12-lab-test-plan.md` (lab test plan), and a section on the front page. Tests: `tests/SccmToolkit.Device.Tests.ps1`.

## 0.13.0 (2026-12-07)

Six checks now give a verdict instead of a bare fact, as decided by the maintainer after reading how other tools treat each setting.

- SCT.CLOUD.004 client communication: **Fail** for plain HTTP (HTTP allowed, Enhanced HTTP off); Pass for HTTPS only or Enhanced HTTP.
- SCT.CLIENT.004 software update-based client installation: **Warning** when on, Pass when off. Its name is now worded as the good state, "Software update-based client installation is off".
- SCT.SUP.003 software update points: **Warning** when any does not use SSL to WSUS, Pass when all do. The database type stays a fact.
- SCT.ACCT.002 discovery accounts: **Warning** when a named account is used, Pass when none is. The same treatment as the network access account.
- SCT.DISC.001 discovery methods: **Warning** when Heartbeat Discovery is off; otherwise Info as before.
- SCT.SEC.005: **Warning** when signing, SHA-256 or encryption is off, Pass otherwise. Renamed "Signing and encryption are required". Encryption is off by default in the product, so expect this warning on most sites. The approval method stays a fact.
- Inventory and count checks stay Info.
- Check Ids: the maintainer decided to keep the Ids as built and change the planning list instead. Nothing is renamed.

On the lab site this turns three Info rows into Warnings (WSUS without SSL, a discovery account, encryption off) and two into Passes.

## 0.12.1 (2026-12-07)

From the second run on the live lab site (0.12.0, 52 checks, 7 seconds, none failed to read).

- SCT.INV.005 SMS Providers and site database server: the database name stayed empty because the site returns the database list as one comma-separated value. Both shapes are now read.
- Three more fact checks (Info), 55 in all: SCT.SEC.005 `Test-SctSigningAndEncryption` (require signing, require SHA-256, use encryption, client approval), SCT.SUP.004 `Test-SctUpdateClientSetting` (software update switches in the default client settings), SCT.INV.007 `Test-SctReportingPoint`.
- SCT.CLIENT.004 is verified on 2603 for the off state (compared with the console).
- Seen with a row for the first time on a live site: SCT.INV.003 (one distribution point) and the catalog read of SCT.REPL.006 (no catalog listed).

## 0.12.0 (2026-12-07)

Written from a read-only snapshot of a live 2603 site. The module now has 52 checks.

- **First four checks verified against the console**: SCT.OPS.001 (component status), SCT.CLOUD.004 (communication security), SCT.CLIENT.001 (client push) and SCT.CLIENT.003 (push accounts). `Get-SctCheck` and the reports show them as verified on 2603.
- **SCT.CLIENT.001 had NTLM fallback backwards.** The value 3 means fallback is allowed and 2 means it is not. The check treated 3 as Kerberos-only, so it warned about NTLM on sites where fallback is off and stayed quiet where it is on. Found by comparing with the console; rerun it on any site assessed with an earlier version.
- SCT.DISC.001 discovery methods: Network Discovery is read from its own property (`Discovery Enabled`), and Heartbeat Discovery is now included.
- New SCT.CLOUD.004 `Test-SctClientCommunication`: HTTPS only, Enhanced HTTP or plain HTTP, the revocation list and PKI client certificate options, and which management and distribution points run on HTTPS.
- New SCT.CLIENT.004 `Test-SctUpdateBasedClientInstall`: whether the site publishes the client to WSUS.
- New SCT.ACCT.002 `Test-SctDiscoveryAccount`: the accounts Active Directory discovery runs as.
- New SCT.SUP.003 `Test-SctUpdatePointConnection`: SSL to WSUS, ports, proxy and the WSUS database type for each software update point.
- New SCT.JOIN.002 `Test-SctCloudClientSetting`: the cloud services switches in the default client settings (Entra registration, cloud management gateway, cloud distribution points).
- New SCT.SITE.003 `Test-SctMaintenanceTask`: the maintenance tasks and which are off.
- Ten more checks from the agreed check list, with the Ids that list gives them: SCT.CLIENT.005 `Test-SctActiveDirectoryPublishing`, SCT.CLIENT.007 `Test-SctClientVersion`, SCT.INV.001 `Test-SctHierarchy`, SCT.INV.002 `Test-SctSiteSystemRole`, SCT.INV.005 `Test-SctProviderAndDatabase`, SCT.REPL.004 `Test-SctConfigurationBaseline`, SCT.REPL.007 `Test-SctCollection`, SCT.REPL.008 `Test-SctClientSetting`, SCT.REPL.011 `Test-SctOsDeploymentContent`, SCT.CLOUD.003 `Test-SctEntraConnection`. A new report area, "Site inventory", holds the INV checks.
- Three more from the check list: SCT.INV.003 `Test-SctDistributionPoint` (distribution points, PXE, pull, internet-facing; the PXE password is never put in the result), SCT.REPL.006 `Test-SctThirdPartyUpdateCatalog`, SCT.REPL.009 `Test-SctAntimalwarePolicy`.
- The communication check carries the Id the check list gives it, SCT.CLOUD.004.
- New `Export-SctCombinedReport`: one HTML page from two saved runs, the site assessment and the Microsoft 365 pack. It shows seven migration topics side by side (the site's finding next to Intune's), then every site check and every pack test. Each side keeps its own status words; nothing is translated and there is no overall score. The pairs are the table `$script:SctPairTable`. First version, for the maintainer to react to.
- All nineteen new checks report **Info** (facts only). Whether any of them should warn or fail is a decision for the maintainer and is not built.
- New page `docs/09-device-side-plan.md`: research only. Candidate checks that would run on a device (is it ready to lose its client), how client removal and update scan source clean-up are done and delivered, and the decisions it waits for. Nothing in it is built.
- Snapshot tool: new switch `-SkipRowCounts` for large or production sites; four class names corrected (`SMS_ServiceWindow`, `SMS_CM_UpdatePackages`, `SMS_Scripts`; `SMS_StatusMessageQuery` dropped).
- Snapshot tool: values in name-and-value rows are now hidden by the setting's name (certificate hashes were written to file 07), and classes with no row or one row show a count instead of "FAILED".

## 0.11.1 (2026-12-07)

Fixes from the **first run against a live site** (Microsoft's lab kit, Configuration Manager 2603, Windows PowerShell 5.1; 32 of 33 checks ran, in 5 seconds).

- SCT.SEC.002 boot image command support: the SMS Provider answers "Generic failure" when the query names properties of `SMS_BootImagePackage`; the check now reads the whole object.
- SCT.CLIENT.002 inactive clients: `ClientsTotal` turned out to be the number of members of the collection, including devices with no client. Clients are now active plus inactive; the member count is kept in `Data.Members`.
- SCT.REPL.010 packages: the packages Configuration Manager creates for itself (client package, client piloting package, User State Migration Tool) are no longer counted as work; they are shown apart as `Data.BuiltIn`.
- A check that breaks during a run is reported under its real name and area instead of its function name.
- New maintainer tool `tools/Export-SctSiteSnapshot.ps1`: a read-only snapshot of how a live site stores its settings, with secrets hidden, for writing and correcting checks.

## 0.11.0 (2026-12-05)

- **The status `Error` is renamed `Investigate`**, as decided by the maintainer. It means the check could not read what it needs or something went wrong in it. `Skipped` stays for "the account lacks access". Runs saved by older versions still load; their rows say `Error`.
- The HTML report, the run script's summary and the Pester run use the new word.

## Pack 0.2.0 (2026-12-04)

Sixteen more tests; the pack now covers all four themes (twenty-two tests).

- 1xxx enrollment: 1001 MDM authority (runs MT.1105), 1002 automatic MDM enrollment (skipped without `Policy.Read.All`), 1003 enrollment restrictions, 1004 device limit (information), 1005 Enrollment Status Page.
- 4xxx replacement coverage: 4001 no-policy-is-not-compliant (MT.1054), 4002 Windows compliance policy assigned, 4003 configuration profiles (information), 4004 update ring assigned, 4005 feature update builds (MT.1102), 4006 Win32 apps assigned, 4007 BitLocker (MT.1123), 4008 Windows LAPS (MT.1177), 4009 attack surface reduction (MT.1178), 4010 Autopilot profile assigned, 4011 device clean-up rule (MT.1053).
- Verdict rule: a test that could not run (missing permission, failed read) ends as Investigate with the reason; a test that ran and found nothing configured ends as Failed. Assigned = any include assignment.
- The test workflow now validates the pack with Maester's `Test-MtPack` on every push.

## 0.10.1 (2026-12-04)

Default limits changed, as decided by the maintainer:

- SCT.SRV.001 site server disks: warning below 20% free (was 15), fail below 10% (was 5).
- SCT.COLL.001 incremental collections: warning above 125 (was 200), and a new fail limit above 200 (`-FailIncremental`).
- Full Administrators stays at 5.

## Pack 0.1.0 (2026-12-04)

The Microsoft 365 half begins: a Maester pack in `maester-pack/configmgr-migration` (code `CMMIG`) and its run script `Invoke-CmMigrationPack.ps1`. Module version unchanged.

- MP.CMMIG.2001 Windows devices in Intune by who manages them (information).
- MP.CMMIG.2002 workloads Intune manages on co-managed devices (information).
- MP.CMMIG.2003 Configuration Manager client health on co-managed devices.
- MP.CMMIG.2004 co-managed devices have synced with Intune in the last 21 days.
- MP.CMMIG.3001 Windows devices in Microsoft Entra ID by join type (information).
- MP.CMMIG.3002 enabled Windows device objects are not stale (90 days).

Validated with Maester 3.0's `Test-MtPack` and run offline against made-up devices. Not run against a tenant.

## 0.10.0 (2026-12-04)

- **Skip handling.** `Invoke-SctAssessment` tests once what the account can read beyond the SMS Provider (`Test-SctAccess`), warns on screen naming the checks it will skip and why, carries on, and returns a row with the new status `Skipped` and the reason for each. `Get-SctCheck` has a `Requires` column. The HTML report, the run script's summary and the Pester run all show skipped checks apart from findings.
- SCT.SRV.001 site server disks have free space (warning below 15% free, fail below 5%).
- SCT.SRV.002 members of the local Administrators group of the site server.
- 33 checks.

## 0.9.0 (2026-12-04)

Seven checks on data Microsoft documents (31 checks in total). Check Ids in new areas `BG` and `COLL`, and `REPL.010` / `REPL.012`, were chosen to stay clear of the numbers proposed in the project's check list.

- SCT.BG.001 boundary groups without boundaries or site systems.
- SCT.COLL.001 incrementally updated collections against Microsoft's guidance of about 200.
- SCT.COLL.002 collections that carry collection variables (a place secrets are kept).
- SCT.SUP.002 automatic deployment rules, and enabled rules whose last run failed.
- SCT.REPL.010 classic packages to replace.
- SCT.REPL.012 deployments by type.
- SCT.OPS.005 distribution point groups with content errors.

## 0.8.0 (2026-12-04)

- `Invoke-SccmAssessment.ps1`: one command that checks requirements, runs every check with progress on screen, and writes `results.json`, `results.csv`, `assessment.html` and `summary.md` into `.\Output\<time stamp>\`. `Output/` is in `.gitignore`.
- `Verified` and `VerifiedOn` on every result row and in `Get-SctCheck`: whether a check has been confirmed on a live site, separate from whether Microsoft documents its data. All checks are unverified today. The HTML report says how many and has a Verified column; saved JSON carries both.

## 0.7.1 (2026-12-04)

Documentation and comments only; no change in behaviour.

- Full help (`Get-Help <command> -Full`) for every function: what each check reads, how it decides, why it matters, what is not verified.
- Comments in the module: a layout guide and rules at the top, and a note at each line that is not obvious.
- New `docs/` folder (overview, usage, check reference, maintaining, decisions, sources and licences, status and roadmap), `CONTRIBUTING.md` and this file.

## 0.7.0 (2026-12-04) - pull request 8

- `Export-SctResult`, `Import-SctResult`: keep a run as a JSON file.
- `Compare-SctResult`: which checks changed status between two runs.
- `Export-SctHtmlReport`: one self-contained page, findings first.

## 0.6.0 (2026-12-04) - pull request 7

Site operations checks: SCT.OPS.001 component status, SCT.OPS.002 site system status, SCT.OPS.003 software update synchronization, SCT.OPS.004 boundaries without a boundary group.

## 0.5.0 (2026-12-04) - pull request 6

Security checks: SCT.SEC.001 PXE password, SCT.SEC.002 boot image command support, SCT.SEC.003 administrative users, SCT.SEC.004 forests.

## 0.4.0 (2026-12-04) - pull request 5

Co-management and cloud checks: SCT.COMGMT.002 workloads on Intune, SCT.COMGMT.005 clients enrolled in Intune, SCT.JOIN.001 join state, SCT.CLOUD.001 cloud management gateway.

## 0.3.0 (2026-12-04) - pull request 4

- Every result row carries `Priority` and `DataSource`, from one check table. `Get-SctCheck` lists the checks.
- SCT.CLIENT.003 client push accounts, SCT.ACCT.001 network access accounts, SCT.DISC.001 discovery methods.

## 0.2.0 (2026-12-04) - pull request 3

SCT.CLIENT.006 servers and workstations, SCT.REPL.001 applications, SCT.REPL.003 task sequences, SCT.SUP.001 software update points, SCT.SITE.002 site backup task.

## 0.1.0 (2026-12-04) - pull request 1

- The module, the result row, the runner `Invoke-SctAssessment`, unit tests, and the test workflow for Windows PowerShell 5.1 and PowerShell 7.
- SCT.SITE.001 site version, SCT.COMGMT.001 co-management configured, SCT.CLIENT.001 client push, SCT.CLIENT.002 inactive clients.

Pull request 2 changed the copyright line in `LICENSE` to "SCCM-Toolkit contributors" (no version change).
