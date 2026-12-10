Reports how clients are allowed to talk to the site: HTTPS only, Enhanced HTTP, or plain HTTP.

This row shows site check `SCT.CLOUD.004` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Compared with the console on Configuration Manager Turn on Enhanced HTTP now: Administration > Site Configuration > Sites > Properties > Communication Security, option "Use Configuration Manager-generated certificates for HTTP site systems". It is one setting, needs no certificates of your own, and is also what lets the network access account go. Check first that no client or site system is on a version too old for it. Where the organisation has a PKI, plan the move of the site systems to HTTPS as well. Microsoft has deprecated plain HTTP client communication, and co-management through a cloud management gateway needs one of the two. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http.
- Where to look in the console: Administration > Site Configuration > Sites > Properties > Communication Security

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Turn on Enhanced HTTP, or move the site systems to HTTPS with PKI certificates: Administration > Site Configuration > Sites > Properties > Communication Security, option "Use Configuration Manager-generated certificates for HTTP site systems". Microsoft has deprecated plain HTTP client communication, and co-management through a cloud management gateway needs one of the two. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http).

<!--- Results --->
%TestResult%