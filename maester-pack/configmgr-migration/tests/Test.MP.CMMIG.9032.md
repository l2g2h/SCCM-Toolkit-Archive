Reports fixed disks on the site server that are low on free space.

This row shows site check `SCT.SRV.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: On the site server: File Explorer > This PC, or Disk Management

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Free or add disk space on the site server before any site update or content change: delete or stop distributing content that is no longer needed, move backups and old logs off the drive, move the content library to another drive, or extend the volume. Site updates expand their files on the site server and fail part-way without room. (The Content Library Cleanup tool only cleans distribution points, not the site server.) See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/the-content-library).

<!--- Results --->
%TestResult%