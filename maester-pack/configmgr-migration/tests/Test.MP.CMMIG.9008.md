Reports whether automatic site-wide client push is on and whether it may fall back to NTLM.

This row shows site check `SCT.CLIENT.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **High**.
- Data source: Undocumented by Microsoft.
- Compared with the console on Configuration Manager First, turn off the fallback to NTLM now, whatever is decided about client push: Administration > Site Configuration > Sites > Client Installation Settings > Client Push Installation, General tab. Then turn automatic client push off: it installs the client again on devices that are being moved to Intune. A device that still needs the client should get it from Intune instead (a co-management settings policy for Autopilot devices, or ccmsetup.msi deployed as an Intune app). See https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation.
- Where to look in the console: Administration > Sites > Client Installation Settings > Client Push Installation (General and Accounts tabs)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Decide whether automatic client push is still wanted. On the way to Intune it usually is not: new devices get the client from Intune or Autopilot. If it stays on, turn off the fallback to NTLM and install the client with Kerberos only: Administration > Site Configuration > Sites > Client Installation Settings > Client Push Installation. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation).

<!--- Results --->
%TestResult%