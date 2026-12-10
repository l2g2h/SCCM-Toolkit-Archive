Reports whether the site publishes the client to WSUS (software update-based client installation).

This row shows site check `SCT.CLIENT.004` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Compared with the console on Configuration Manager Turn software update-based client installation off when devices are meant to move to Intune, otherwise a device that scans the software update point gets the client again: Administration > Site Configuration > Sites > Client Installation Settings > Software Update-Based Client Installation. A device that still needs the client can get it from Intune instead (a co-management settings policy for Autopilot devices, or ccmsetup.msi deployed as an Intune app). See https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#BKMK_DeployClientSUP.
- Where to look in the console: Administration > Site Configuration > Sites > Client Installation Settings > Software Update-Based Client Installation

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Software update-based client installation publishes the client to the software update point so that Windows Update installs it. Turn it off when devices are meant to move to Intune, otherwise a device that scans the update point gets the client again: Administration > Site Configuration > Sites > Client Installation Settings > Software Update-Based Client Installation. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#BKMK_DeployClientSUP).

<!--- Results --->
%TestResult%