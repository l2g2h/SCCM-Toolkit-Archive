Lists which Active Directory and network discovery methods are enabled.

This row shows site check `SCT.DISC.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Hierarchy Configuration > Discovery Methods

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Turn Heartbeat Discovery on (the default is every 7 days) and keep its schedule shorter than the Delete Aged Discovery Data task: Administration > Hierarchy Configuration > Discovery Methods > Heartbeat Discovery. Without it client records are not kept alive, so the inactive-client count in this report cannot be trusted; fix this before sizing the migration. If the site will be switched off within a few weeks, it can be left as it is, with a note that client records may be stale. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/run-discovery).

<!--- Results --->
%TestResult%