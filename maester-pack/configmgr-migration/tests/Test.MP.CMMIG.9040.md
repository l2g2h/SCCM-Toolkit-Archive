Reports whether the site publishes itself to Active Directory, and the client install properties it publishes.

This row shows site check `SCT.CLIENT.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Sites > Properties > Publishing; Client Installation Settings > Client Push Installation > Installation Properties

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

While the site publishes to Active Directory, domain-joined devices find it there and client setup reads its installation properties from there. Before devices leave the domain, give them another way to find the site (a cloud management gateway, or properties on the ccmsetup command line). When the site is retired, stop publishing (Sites > Properties > Publishing) and remove its entries from the System Management container. Deleting those entries needs an Active Directory administrator, so book that step in the retirement plan. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties-published-to-active-directory-domain-services).

<!--- Results --->
%TestResult%