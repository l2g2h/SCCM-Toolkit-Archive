Reports site system roles that are in a warning or critical state.

This row shows site check `SCT.OPS.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Monitoring > System Status > Component Status, Site Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

In Monitoring > System Status > Site Status, open the messages of each site system role that is not OK. Typical causes are a full disk, a stopped service or a server that no longer exists; remove roles from servers that have been retired: Administration > Site Configuration > Servers and Site System Roles. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system).

<!--- Results --->
%TestResult%