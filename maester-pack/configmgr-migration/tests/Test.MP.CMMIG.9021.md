Reports distribution points that answer PXE requests without a password.

This row shows site check `SCT.SEC.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Distribution Points > properties > PXE tab

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Set a PXE password on every PXE-enabled distribution point: Administration > Distribution Points > Properties > PXE tab, "Require a password when computers use PXE". Without one, anyone on the network who can start a PXE boot can read the boot media and what it carries. If PXE is no longer used, turn it off on that distribution point. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/osd/deploy-use/use-pxe-to-deploy-windows-over-the-network).

<!--- Results --->
%TestResult%