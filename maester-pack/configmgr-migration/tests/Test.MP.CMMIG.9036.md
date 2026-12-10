Lists the accounts that Active Directory discovery methods run as.

This row shows site check `SCT.ACCT.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Hierarchy Configuration > Discovery Methods > each Active Directory method > the account on its search location

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Record each named discovery account and confirm it has read access to its search location only: Administration > Hierarchy Configuration > Discovery Methods. A named account is normal where the site reads another forest. When devices leave Active Directory, turn the discovery method off altogether; the account is then no longer needed and can be disabled. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts).

<!--- Results --->
%TestResult%