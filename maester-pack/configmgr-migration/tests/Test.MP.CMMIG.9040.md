Reports whether the site publishes itself to Active Directory, and the client install properties it publishes.

This row shows site check `SCT.CLIENT.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Sites > Properties > Publishing; Client Installation Settings > Client Push Installation > Installation Properties

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

The result text says what was found. What each check reads, decides and why is in the toolkit's check reference: [docs/03-checks.md](https://github.com/l2g2h/SCCM-Toolkit/blob/main/docs/03-checks.md).

<!--- Results --->
%TestResult%