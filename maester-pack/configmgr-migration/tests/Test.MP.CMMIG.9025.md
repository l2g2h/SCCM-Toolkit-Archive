Reports boundary groups that have no boundaries or no site systems.

This row shows site check `SCT.BG.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Low**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Hierarchy Configuration > Boundary Groups (Member Count and Site System Count columns)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

For a site that is being migrated or retired, leave empty boundary groups alone and fix only a group whose clients cannot get content: Administration > Hierarchy Configuration > Boundary Groups, columns Member Count and Site System Count. A group with boundaries and no site systems leaves its clients without a content source unless a neighbour or the default site boundary group covers them. Before deleting any group, check that no deployment or site assignment depends on it. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups).

<!--- Results --->
%TestResult%