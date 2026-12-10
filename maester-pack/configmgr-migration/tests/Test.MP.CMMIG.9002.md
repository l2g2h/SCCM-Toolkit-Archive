Reports whether the built-in site backup maintenance task is enabled.

This row shows site check `SCT.SITE.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Sites > Site Maintenance > Backup Site Server

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Make sure the site can be recovered: either enable the Backup Site Server maintenance task (Administration > Site Configuration > Sites > Site Maintenance) or confirm that a SQL Server backup of the site database is taken and tested, which Microsoft supports as the alternative. Confirm a good backup exists before the first migration change (enabling cloud attach, a site update, removing roles). Keep a final backup after the site is switched off, for audit and for questions about what was deployed. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/manage/backup-and-recovery).

<!--- Results --->
%TestResult%