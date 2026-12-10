Reads the site version and reports whether Microsoft still supports it.

This row shows site check `SCT.SITE.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Sites (version, build)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Update the site to a supported current branch version through Administration > Updates and Servicing, running the prerequisite check first. Each version is supported for 18 months; a site out of support gets no fixes, and its cloud features (cloud attach, co-management) can stop working with the service. If the site is to be retired within the support window, record that as the decision instead. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions).

<!--- Results --->
%TestResult%