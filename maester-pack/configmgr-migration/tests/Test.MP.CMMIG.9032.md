Reports fixed disks on the site server that are low on free space.

This row shows site check `SCT.SRV.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: On the site server: File Explorer > This PC, or Disk Management

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Do this before anything else in the project: a full disk stops the site, and with it policy and content for every device. For a site that is being migrated the cheapest fix is to remove content that will not move to Intune (see the content distribution finding) and to move backups and old logs off the drive. Extend the volume, or move the content library to another drive, only if a site update is still planned: site updates expand their files on the site server and fail part-way without room. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/the-content-library).

<!--- Results --->
%TestResult%