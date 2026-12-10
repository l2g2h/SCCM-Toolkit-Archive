Reports whether co-management is configured at the site.

This row shows site check `SCT.COMGMT.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Decide first which path the project takes: co-management (devices keep the client for a while and workloads move to Intune one by one) or straight to Intune (each device is reset or enrolled again, and this finding is then expected). For co-management, enable it at Administration > Cloud Services > Cloud Attach > Configure Cloud Attach, with automatic enrollment set to a pilot collection first; it needs Microsoft Entra hybrid joined or joined devices, Intune licences and the MDM authority set to Intune. The Intune side of those prerequisites is tested by the Maester pack of this toolkit (tests MP.CMMIG.1001 to 1005). See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/comanage/how-to-enable).

<!--- Results --->
%TestResult%