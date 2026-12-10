Reports the share of clients in All Systems that the site counts as inactive.

This row shows site check `SCT.CLIENT.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Monitoring > Client Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

In Monitoring > Client Status, sort the inactive clients by last activity. Remove records of devices that no longer exist (or let the maintenance task Delete Inactive Client Discovery Data do it), and repair the clients on devices that do. Settle this before the migration is planned: the count of real devices to move depends on it. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/clients/manage/monitor-clients).

<!--- Results --->
%TestResult%