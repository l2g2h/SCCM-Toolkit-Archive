Counts clients that report a co-management state and how many of them are enrolled in Intune.

This row shows site check `SCT.COMGMT.005` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Compare the number of clients the site reports as enrolled with what Intune holds. The usual causes for a client that is not enrolled are a device that is not hybrid joined or joined, a user without an Intune licence, or an enrollment restriction. To find which, run the device module of this toolkit on a sample of those devices (its join state and enrollment checks name the cause), or read CoManagementHandler.log on the device. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/comanage/how-to-monitor).

<!--- Results --->
%TestResult%