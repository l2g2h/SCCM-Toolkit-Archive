Lists the members of the local Administrators group on the site server.

This row shows site check `SCT.SRV.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: On the site server: Computer Management > Local Users and Groups > Groups > Administrators

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Review who is a local administrator of the site server: Computer Management > Local Users and Groups > Groups > Administrators. Anyone in that group can take over the site and every device it manages. Keep it to the accounts and groups that administer the server, replace personal accounts with a group, and remove what is left from old projects. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/security-and-privacy-for-site-administration).

<!--- Results --->
%TestResult%