Checks that Intune holds at least one **endpoint security antivirus policy** for Windows (Endpoint security > Antivirus) and that it is assigned.

- **Passed**: at least one is assigned.
- **Failed**: none is assigned.

Pairs with the site check `SCT.REPL.009` (antimalware policies in Configuration Manager).

Not read: older antivirus policies made before the settings catalog, security baselines, and antivirus settings placed in an ordinary configuration policy. If your antivirus settings live in one of those, this test fails although devices are covered; say so in your notes.

Why it matters for a migration: when the Endpoint Protection workload moves to Intune, the site's antimalware policies stop applying. Devices then fall back to Microsoft Defender defaults unless Intune delivers a policy.

Not yet run against a tenant.

#### Remediation action

[Antivirus policy for endpoint security in Intune](https://learn.microsoft.com/intune/intune-service/protect/endpoint-security-antivirus-policy).

#### Related links

- [Co-management workloads: Endpoint Protection](https://learn.microsoft.com/intune/configmgr/comanage/workloads#endpoint-protection)

<!--- Results --->
%TestResult%
