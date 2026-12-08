# Configuration Manager site assessment (imported): a Maester pack

Status: version 0.1.1, **draft**. 56 tests, one for each site check of the SccmToolkit module. Validated with Maester's own checker and run offline against a made-up results file. **Not yet run with the results of a real site.**

## What it is

The SccmToolkit module assesses an on-premises Configuration Manager site and writes `results.json`. This pack shows those results inside a Maester report, next to Maester's own Microsoft 365 tests and the companion pack [configmgr-migration](../configmgr-migration/README.md).

It does **not** connect to the site. It reads the results file ("import shape"). A later version may read the site live through a Maester connector; that needs the site module on the PowerShell Gallery and is on the roadmap ([docs/07](../../docs/07-status-and-roadmap.md)).

## How to use it

1. On a computer that can reach the site, run the assessment (see [docs/02-using.md](../../docs/02-using.md)):
   `.\Invoke-SccmAssessment.ps1` writes `.\Output\<time stamp>\results.json`.
2. On the computer where Maester runs (PowerShell 7, Maester 3), tell the pack where the file is. Either copy `results.json` into the folder you run Maester from, or put the path in `maester-config.json`:
   ```json
   { "GlobalSettings": { "ConfigMgrSite.ResultsPath": "C:\\Runs\\Contoso\\results.json" } }
   ```
3. Run the pack: `Invoke-MtTest -Path <this folder>`, or include it in a Maester run.

The results file names the site and can name servers and accounts. Keep it, and any Maester report made from it, as carefully as the site itself.

## How the toolkit's words appear in Maester

Decided by the maintainer on 2026-12-08 ("use Maester's system fully"); **a review item after the first live runs**.

| Toolkit status | Maester result | Notes |
|---|---|---|
| Pass | Passed | |
| Fail | Failed | Result text starts "Fail:" |
| Warning | Failed | Result text starts "Warning:". Both are decided findings; Maester keeps Investigate for what a person must decide |
| Info | Passed | Reported with severity Info |
| Investigate | Investigate | The toolkit could not judge or could not run the check |
| Skipped | Skipped | Nothing to judge |
| check not in the file | Skipped | An older toolkit version made the file |
| no results file | Investigate | The test could not run |

- **Severity** is the check's Priority (High, Medium, Low), or Info for an information row. It is set when the test runs, not in the test's attribute: Maester lets the attribute win, which would hide Info. The cost is that Maester's test list shows no severity for these tests before a run. Change one in Maester's config (`TestSettings`) if you rate it differently.
- **UserImpact and ImplementationCost** (Maester's "what do I fix first" ratings) are not written yet. Proposals are with the maintainer; once accepted they go into the table at the top of `tools/Build-SctMaesterPack.ps1`.
- Each test carries the tags `ConfigMgrSite` and its check Id (for example `SCT.SITE.001`), so `-Tag` can select them.
- A result shows the check's summary, when the assessment ran, the toolkit version, whether the check has been compared with the console, and its source link. The row's raw data is not shown.

## Maintaining it

The test files are **generated**. Do not edit them. After adding or renaming a site check, run `.\tools\Build-SctMaesterPack.ps1` and commit the result; the unit test `tests/SccmSitePack.Tests.ps1` fails until the pack matches the module. The two helpers in `helpers/` are written by hand. After changing them, run `pwsh -File .\tests\SitePack.OfflineRun.ps1 -MaesterModule <path to Maester.psd1>`: it runs the pack against a made-up results file and checks every line of the table above. The test workflow runs it on every push.

## Provisional, for the maintainer to confirm

- The pack's code `CMSITE`, its Id `l2g2h.configmgr-site` and this folder name.
- The shape of the test Id: `MP.CMSITE.SITE001` for `SCT.SITE.001` (Maester reads everything between `MP.` and the last dot as the pack's code, so `MP.CMSITE.SITE.001` would belong to a pack coded `CMSITE.SITE`).
- One pack beside the migration pack, rather than adding these tests to it.
- Tags cannot say Fail or Warning (a tag is fixed when the test is written); the result text does.

## Licence

MIT. See [LICENSE](LICENSE).
