Counts the Windows **platform scripts** and **Remediations** Intune holds, and how many of each are assigned.

This is an information row. It always passes. There is no right number; it shows how much scripted work already lives in Intune, to set against the Run Scripts and script-based configuration items in the site (site check `SCT.REPL.013`).

Remediations published by Microsoft are not counted. Script names and contents are not shown.

Why it matters for a migration: scripts are the part of a site nobody inventories. Each one that still matters needs a home in Intune before the client is removed.

Not yet run against a tenant.

#### Remediation action

None for the row itself. See [Use PowerShell scripts on Windows devices in Intune](https://learn.microsoft.com/intune/intune-service/apps/powershell-scripts) and [Remediations](https://learn.microsoft.com/intune/intune-service/fundamentals/remediations).

#### Related links

- [deviceManagementScript resource type](https://learn.microsoft.com/graph/api/resources/intune-shared-devicemanagementscript?view=graph-rest-beta)

<!--- Results --->
%TestResult%
