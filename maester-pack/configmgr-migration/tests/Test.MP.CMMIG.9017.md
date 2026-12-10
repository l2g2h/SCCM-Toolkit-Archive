Reports site components that are in a warning or critical state since midnight.

This row shows site check `SCT.OPS.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Compared with the console on Configuration Manager For a site that is being migrated, fix only the components the migration depends on (management point, policy, collection evaluation, cloud attach, discovery); record the rest and leave them. For each of those, open its messages in Monitoring > System Status > Component Status (right-click > Show Messages > All) and read the matching log on the site server. See https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system.
- Where to look in the console: Monitoring > System Status > Component Status, Site Status

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

In Monitoring > System Status > Component Status, open the messages of each component in Critical or Warning state (right-click > Show Messages > All) and read the matching log on the site server. Reset the counts after fixing the cause, so that new problems stand out. A site with standing component errors should not be upgraded or changed until they are understood. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system).

<!--- Results --->
%TestResult%