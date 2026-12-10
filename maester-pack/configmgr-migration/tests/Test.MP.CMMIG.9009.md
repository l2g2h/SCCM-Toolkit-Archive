Lists the client push installation accounts configured at the site.

This row shows site check `SCT.CLIENT.003` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Compared with the console on Configuration Manager 2603.
- Where to look in the console: Administration > Sites > Client Installation Settings > Client Push Installation (General and Accounts tabs)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Once automatic client push is off (see the client push finding), remove every client push account from the site, then disable those accounts in Active Directory: Client Push Installation > Accounts tab. Each one is a local administrator on the computers it installs to and its password has been stored on the site for years. If an account must stay for now, change its password, make sure it is not a domain administrator and deny it interactive sign-in. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts).

<!--- Results --->
%TestResult%