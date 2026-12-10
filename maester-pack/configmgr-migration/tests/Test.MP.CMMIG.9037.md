Reports how each software update point connects to WSUS: ports, SSL, and the WSUS database.

This row shows site check `SCT.SUP.003` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Medium**.
- Data source: Undocumented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Administration > Site Configuration > Servers and Site System Roles > Software update point > Properties

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Configure the software update point and WSUS to use SSL: put a server certificate on the WSUS site in IIS, require SSL on its virtual directories, run "wsusutil configuressl", then tick "Require SSL communication to the WSUS server" on the software update point: Administration > Site Configuration > Servers and Site System Roles > Software update point > Properties. Without SSL a device on the same network can be fed false update data. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/sum/get-started/software-update-point-ssl).

<!--- Results --->
%TestResult%