Reports distribution point groups that have content in an error state.

This row shows site check `SCT.OPS.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Monitoring > Distribution Status > Distribution Point Group Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

In Monitoring > Distribution Status > Content Status, find the content that failed or is still in progress and redistribute it, or remove it from distribution points that no longer need it. Read distmgr.log on the site server for the reason. Content that will not be used after the move to Intune can be removed instead of repaired. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/monitor-content-you-have-distributed).

<!--- Results --->
%TestResult%