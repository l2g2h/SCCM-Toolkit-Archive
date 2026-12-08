Shows the **co-management settings** policies in Intune (Devices > Enrollment > Windows > Co-management settings) and who they are assigned to.

This is an information row. It always passes. A co-management settings policy makes Intune install the Configuration Manager client on new Windows Autopilot devices. Whether you want one depends on where the migration is going: towards co-management for new devices, or towards Intune only.

Why it matters for a migration: a forgotten policy keeps putting new devices onto the site you are trying to retire; a missing one leaves new devices without the client while workloads are still on the site.

The client's command line is deliberately not shown: it can name servers.

Not yet run against a tenant.

#### Remediation action

None for the row itself. See [Co-management with Windows Autopilot](https://learn.microsoft.com/intune/configmgr/comanage/autopilot-enrollment).

#### Related links

- [deviceComanagementAuthorityConfiguration resource type](https://learn.microsoft.com/graph/api/resources/intune-onboarding-devicecomanagementauthorityconfiguration?view=graph-rest-beta)

<!--- Results --->
%TestResult%
