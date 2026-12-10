Reports whether the last software update synchronization succeeded.

This row shows site check `SCT.OPS.003` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Servers and Site System Roles; Monitoring > Software Update Point Synchronization Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Decide first whether Windows updates stay with the site. If they move to Intune update rings or Windows Autopatch, do not repair this software update point; plan its removal. If they stay, open Monitoring > Software Update Point Synchronization Status and read wsyncmgr.log and WCM.log on the site server; common causes are a stopped WSUS service, a proxy change, or a WSUS database in need of maintenance. Either way treat it as urgent: until it is fixed or the workload has moved, devices get no new updates from the site. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/sum/get-started/synchronize-software-updates).

<!--- Results --->
%TestResult%