Reports the site's signing and encryption settings and how new computers are approved.

This row shows site check `SCT.SEC.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Sites > Properties > Signing and Encryption; Sites > Hierarchy Settings > Client Approval and Conflicting Records

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Turn on the site signing and encryption options that are off: Administration > Site Configuration > Sites > Properties > Signing and Encryption ("Require signing", "Require SHA-256", "Use encryption"). Check first that no client older than the options allow is still in use, because such clients stop communicating. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/security/plan-for-security#signing-and-encryption).

<!--- Results --->
%TestResult%