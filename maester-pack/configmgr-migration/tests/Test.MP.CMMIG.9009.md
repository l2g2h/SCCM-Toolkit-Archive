Lists the client push installation accounts configured at the site.

This row shows site check `SCT.CLIENT.003` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Compared with the console on Configuration Manager Once automatic client push is off (see the client push finding), remove every client push account from the site, then disable those accounts in Active Directory: Client Push Installation > Accounts tab. Each one is a local administrator on the computers it installs to and its password has been stored on the site for years. If an account must stay for now, change its password, make sure it is not a domain administrator and deny it interactive sign-in. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts.
- Where to look in the console: Administration > Sites > Client Installation Settings > Client Push Installation (General and Accounts tabs)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

A client push account must be a local administrator on the computers it installs to, so its password is worth stealing. Make sure none of the accounts is a domain administrator, deny it interactive sign-in, and remove accounts that are no longer needed, or all of them if client push is being retired: Client Push Installation > Accounts tab. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts).

<!--- Results --->
%TestResult%