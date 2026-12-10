Reports distribution point groups that have content in an error state.

This row shows site check `SCT.OPS.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Monitoring > Distribution Status > Distribution Point Group Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

First decide which content is still needed during the move (the client package, task sequence content, applications not yet in Intune). Repair only that: in Monitoring > Distribution Status > Content Status, redistribute what failed or is still in progress, and read distmgr.log on the site server for the reason. Remove the rest from the distribution points instead of repairing it. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/monitor-content-you-have-distributed).

<!--- Results --->
%TestResult%