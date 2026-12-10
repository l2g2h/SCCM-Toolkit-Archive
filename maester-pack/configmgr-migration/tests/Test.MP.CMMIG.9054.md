Reports the site's signing and encryption settings and how new computers are approved.

This row shows site check `SCT.SEC.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Sites > Properties > Signing and Encryption; Sites > Hierarchy Settings > Client Approval and Conflicting Records

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Turn on all three site options now: Administration > Site Configuration > Sites > Properties > Signing and Encryption ("Require signing", "Require SHA-256", "Use encryption"). Every supported client handles them. Do not hold the site back for an old client that cannot: move that device to Intune instead, as a co-managed device whose client is delivered by Intune, which is also less work to keep running. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/security/plan-for-security#signing-and-encryption).

<!--- Results --->
%TestResult%