Reports boot images that have command support (the F8 command prompt) enabled.

This row shows site check `SCT.SEC.002` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Software Library > Operating Systems > Boot Images > properties > Customization

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Command support (F8) in a boot image gives a system command prompt to whoever sits at the device during a task sequence. If imaging is being replaced by Windows Autopilot, this goes away with the boot images; fix it only if task sequences will still run for months. In that case turn it off on boot images used in production and keep it only on a separate image for troubleshooting: Software Library > Operating Systems > Boot Images > Properties > Customization, "Enable command support (testing only)", then update the distribution points. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images).

<!--- Results --->
%TestResult%