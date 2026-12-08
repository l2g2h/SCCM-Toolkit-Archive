# Reports for three scenarios

The maintainer's decision of 2026-12-08: one report does not fit every engagement. There are three situations, and each gets its own set. This page says what each set holds today, what the tools this project learned from do, and what is to be looked at again once more real runs exist. **It is a first version, built to be changed.**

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

## What the tools this project learned from do

Read from the cloned projects on 2026-12-08. Ideas only; no report code is copied from any of them.

| Tool | How it reports | What is worth carrying over |
|---|---|---|
| CMHealthCheck (ConfigMgr) | Collects once into files, then renders the same data as a Word document or as HTML, each in a summary and a detailed form; the report's sections and wording are defined in XML | Collect once, render many ways: here, every report is built from saved `results.json` files. Summary and detail as separate pages: here, the summary page and the findings page |
| cmhealth (ConfigMgr) | One command turns test results into HTML; a `-Detailed` switch adds an index page with a page per test; title, style sheet and footer can be set | An index page that links to detail: here, `index.html`. Not carried over: a style sheet or footer of your own |
| HealthCheck Toolkit (ConfigMgr) | Three separate steps: collect, analyse against rules, generate a Word (or Excel) report from a template; each issue has a category, a classification, a criticality and a written recommendation | A recommendation text for every issue: **not here yet**; our rows say what was found, not what to do. Categories: here, the check's area. A template you can restyle: not here |
| DocumentConfigMgrCB | Documents the whole site as one formatted HTML file (it dropped Word for HTML) | Documentation apart from findings: here, the site documentation page |
| ConfigMgr Client Health | Each device writes to a web service and a SQL database; reporting is done from the database | A central place for device results: here, a file share and one gathered report; a database is one of the recorded possibilities in docs/10 |
| IntuneAssignmentChecker (Intune) | Interactive HTML with charts and tables you can filter, plus CSV | Filtering in the page and charts: **not here**; our pages are plain tables. CSV: here for site and device results |
| IntuneManagement (Intune) | Documents policies in the portal's own wording, to Word, CSV, Markdown or HTML | A document of what Intune holds (not only test results): **not here**; the Intune side has findings only |
| GPOZaurr (Group Policy) | One command, many HTML reports chosen by name | A choice of report by name: here, the scenario |
| Maester | One interactive HTML report with filters by result, severity and tag, plus JSON, Markdown and CSV | Our pack's rows can appear in it once the pack is installed; how to offer that from the run script is an open decision |

## To look at again as more runs are done

Kept here as design points, not decisions. Each is something a real run will show better than a guess.

1. **Recommendation text per finding.** The older ConfigMgr tools and the maintainer's own Copilot pack give a "what to do" for each issue; the site checks give only the finding. Where should it come from: the check's help, a table, the Microsoft source link?
2. **A Word document for the Intune scenario**, and Intune findings inside the CoManagement Word document. Today Word is built from site checks only.
3. **What a post-migration (Intune) report should prove.** Candidate facts: no device still co-managed or hybrid joined; no user still synchronised; every site workload has an assigned Intune replacement; no client left on devices (device check 017); Group Policy settings accounted for. Most exist as tests; a single "left behind" section does not.
4. **A "could not judge" section** on each page, so rows that failed for lack of access are not mixed with findings.
5. **Device results in every scenario's summary**, not only as a linked page: how many devices, which checks fail most.
6. **Executive and technical forms** of the same report, as the maintainer's Secure Score documents have.
7. **Filtering and charts in the page** (as IntuneAssignmentChecker and Maester have), or stay with plain tables that print well.
8. **Comparison with the previous run** in the report set (the module can already compare two site runs).
9. **Fix ratings in the reports.** User impact and cost exist for 26 site checks; the pages do not show them yet.
10. **Branding**: a cover image, colours, the customer's name on every page.
11. **Whether the scenario should also choose which checks run**, not only which reports are written (today: `-SiteOnly` and `-IntuneOnly` on the pack's run script).
12. **Maester's own report** as one of the outputs of the CoManagement and Intune scenarios.

Nothing on this page has been used on a real engagement yet.
