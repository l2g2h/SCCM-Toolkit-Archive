Reads the site version and reports whether Microsoft still supports it.

This row shows site check `SCT.SITE.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Sites (version, build)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Compare the date support ends with the date the migration is planned to finish. The migration itself depends on a supported version: cloud attach and co-management can stop working with the service on a site that is out of support, and such a site gets no fixes. If support ends before the last device has moved, update the site first, through Administration > Updates and Servicing, running the prerequisite check before the update. Each version is supported for 18 months. If the site is retired inside the support window, record that as the decision. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions).

<!--- Results --->
%TestResult%