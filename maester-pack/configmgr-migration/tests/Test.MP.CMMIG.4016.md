Counts the settings in imported Group Policy objects that Intune's **Group Policy analytics** marks as not supported.

This is an information row. It always passes; whether a gap matters is a decision made setting by setting. It is skipped when nothing has been imported (see MP.CMMIG.4014).

The test reads the counts only. To see the settings themselves: Intune admin center > Devices > Manage devices > Group Policy analytics > select the object's percentage.

Group Policy analytics holds only what someone imported: export each Group Policy object as XML (Group Policy Management console > right-click the object > Save Report) and import it in Intune (Devices > Manage devices > Group Policy analytics).

Why it matters for a migration: these are the settings that will silently stop applying when a device leaves Active Directory. Each needs a decision: no longer needed, covered another way, or a reason to wait.

Not yet run against a tenant.

#### Remediation action

[Analyze your on-premises GPOs with Group Policy analytics](https://learn.microsoft.com/intune/intune-service/configuration/group-policy-analytics).

#### Related links

- [groupPolicyMigrationReport resource type](https://learn.microsoft.com/graph/api/resources/intune-gpanalyticsservice-grouppolicymigrationreport?view=graph-rest-beta)

<!--- Results --->
%TestResult%
