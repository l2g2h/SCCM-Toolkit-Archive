# Reports for three scenarios

The maintainer's decision of 2026-12-08: one report does not fit every engagement. There are three situations, and each gets its own set. This page says what each set holds today and what is to be looked at again once more real runs exist. **It is a first version, built to be changed.**

## The three scenarios

| Scenario | When | What you have | What the set holds |
|---|---|---|---|
| **Site** | A Configuration Manager assessment, no cloud side yet | A site run's `results.json` | Summary page, findings, site documentation, Word document; devices when given |
| **CoManagement** | The organisation is co-managed or moving | A site run and an Intune pack run | Everything in Site, plus the side-by-side page and the Intune page |
| **Intune** | Configuration Manager is gone, or was never there | An Intune pack run | Summary page, the Intune page; devices when given. No site pages, no Word document yet |

One command builds any of them, and picks the scenario from the files you give it:

```powershell
# Site
.\Export-SccmReportSet.ps1 -ResultPath .\Output\<run>\results.json

# CoManagement
.\Export-SccmReportSet.ps1 -ResultPath .\Output\<site run>\results.json -PackResultPath .\Output\<pack run>\results.json

# Intune (get the pack results with: .\Invoke-CmMigrationPack.ps1 -IntuneOnly)
.\Export-SccmReportSet.ps1 -PackResultPath .\Output\<pack run>\results.json
```

`-Scenario Site|CoManagement|Intune` forces one. Add `-DeviceResultPath <folder>` for the device report, `-PreparedFor` and `-PreparedBy` for the cover lines.

The pages behind it: `Export-SctHtmlReport` (site findings), `Export-SctSiteDocumentation`, `Export-SctCombinedReport` (side by side), `Export-SctIntuneReport` (Intune alone, new on 2026-12-08), `Export-SctDeviceReport`, `Export-SctWordReport`.

## To look at again as more runs are done

Kept here as design points, not decisions. Each is something a real run will show better than a guess.

1. **Recommendation text per finding.** Built 2026-12-09 for the Intune and Entra tests: each row carries the "Remediation action" text of the test's own page, shown as "What to do". For the 26 site checks that can end in a finding, drafts were written on 2026-12-09 from the Microsoft pages the checks cite (`Get-SctCheck`, column `WhatToDo`; shown in the Word document and in the imported tests' pages). The maintainer reviewed and set all 26, one check at a time, on 2026-12-09; they are written for a site that is being migrated or retired. Shown on the HTML findings page since site module 0.17.1.
2. **A Word document for the Intune scenario**, and Intune findings inside the CoManagement Word document. First version built 2026-12-09 (`Export-SctIntuneWordReport`, `Export-SctWordReport -PackResultPath`). To look at again: the layout, once opened in Microsoft Word on real results.
3. **What a post-migration (Intune) report should prove.** First version built 2026-12-09 as the "Left behind" section (`Get-SctLeftBehind`), with the five lines the maintainer chose: devices still tied to the site, devices still hybrid joined, users still synchronised, Group Policy not carried over, client still installed. Not in it: whether every site workload has an assigned Intune replacement. To look at again after real runs: whether Intune itself can show that the client is still installed (today that line needs the device module), and whether "users still synchronised" belongs for organisations that keep Active Directory on purpose.
4. **A "could not judge" section** on each page, so rows that failed for lack of access are not mixed with findings.
5. **Device results in every scenario's summary**, not only as a linked page: how many devices, which checks fail most.
6. **Executive and technical forms** of the same report.
7. **Filtering and charts in the page**, or stay with plain tables that print well.
8. **Comparison with the previous run** in the report set (the module can already compare two site runs).
9. **Fix ratings in the reports.** User impact and cost exist for 26 site checks; the pages do not show them yet.
10. **Branding**: a cover image, colours, the customer's name on every page.
11. **Whether the scenario should also choose which checks run**, not only which reports are written (today: `-SiteOnly` and `-IntuneOnly` on the pack's run script).
12. **Maester's own report** as one of the outputs of the CoManagement and Intune scenarios.

Nothing on this page has been used on a real engagement yet.
