Reports boundaries that are not a member of any boundary group.

This row shows site check `SCT.OPS.004` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Low**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Hierarchy Configuration > Boundaries (Group Count column)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

For a site that is being migrated, act only if devices in those networks cannot get content or cannot be assigned to the site; otherwise leave these boundaries, they go away with the site. For a site that stays, add each one to a boundary group or delete it: a boundary in no boundary group does nothing (Administration > Hierarchy Configuration > Boundaries, Group Count column). See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups).

<!--- Results --->
%TestResult%