Lists the accounts that Active Directory discovery methods run as.

This row shows site check `SCT.ACCT.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Hierarchy Configuration > Discovery Methods > each Active Directory method > the account on its search location

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

For each Active Directory discovery method that names an account, check whether the site server computer account can read that location instead; if it can, clear the named account. If a named account must stay, give it read access to that container only, and record it so it is removed when the site is retired: Administration > Hierarchy Configuration > Discovery Methods. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts).

<!--- Results --->
%TestResult%