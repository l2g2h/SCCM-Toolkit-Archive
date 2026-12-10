Reports whether network access accounts are configured at the site.

This row shows site check `SCT.ACCT.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Sites > Configure Site Components > Software Distribution > Network access account

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Turn on Enhanced HTTP (or HTTPS) and remove the network access account: Administration > Site Configuration > Sites > Configure Site Components > Software Distribution > Network access account. Every client can read the password of this account, so it is a known way to steal a domain credential. After removing it, disable the account or change its password, because clients keep a copy of the old one. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts#network-access-account).

<!--- Results --->
%TestResult%