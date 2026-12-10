Reports whether the last software update synchronization succeeded.

This row shows site check `SCT.OPS.003` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Servers and Site System Roles; Monitoring > Software Update Point Synchronization Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Open Monitoring > Software Update Point Synchronization Status and read wsyncmgr.log and WCM.log on the site server for the failing point. Common causes are a WSUS service that is stopped, a proxy change, or a WSUS database in need of maintenance. If updates are moving to Intune update rings or Windows Autopatch, decide whether this software update point is still needed at all. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/sum/get-started/synchronize-software-updates).

<!--- Results --->
%TestResult%