Reports whether network access accounts are configured at the site.

This row shows site check `SCT.ACCT.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Sites > Configure Site Components > Software Distribution > Network access account

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

If every client can reach content with its computer account, or through Enhanced HTTP, remove the network access account: Administration > Site Configuration > Sites > Configure Site Components > Software Distribution > Network access account. If it is still needed (workgroup computers, or task sequences on devices not yet joined), give it only the right to read the distribution point shares, never administrative rights, and plan its removal. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts#network-access-account).

<!--- Results --->
%TestResult%