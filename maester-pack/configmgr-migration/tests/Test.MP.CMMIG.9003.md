Reports whether co-management is configured at the site.

This row shows site check `SCT.COMGMT.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

If co-management is the plan, enable it: Administration > Cloud Services > Cloud Attach > Configure Cloud Attach, with automatic enrollment set to a pilot collection first. It needs Microsoft Entra hybrid joined or joined devices, Intune licences and the MDM authority set to Intune. If the plan is to go straight to Intune without co-management, this finding is expected. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/comanage/how-to-enable).

<!--- Results --->
%TestResult%