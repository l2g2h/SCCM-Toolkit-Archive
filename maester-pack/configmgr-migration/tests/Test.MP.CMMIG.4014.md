Checks whether any Group Policy object has been imported into Intune's **Group Policy analytics**.

- **Passed**: at least one report exists.
- **Investigate**: none exists. That is an open item, not a fault: nobody has asked Intune the question yet.

Group Policy analytics holds only what someone imported: export each Group Policy object as XML (Group Policy Management console > right-click the object > Save Report) and import it in Intune (Devices > Manage devices > Group Policy analytics).

Why it matters for a migration: devices that leave Active Directory stop receiving Group Policy. Group Policy analytics is Microsoft's own tool for seeing which settings Intune can deliver instead. Tests 4015 and 4016 read its answers.

Not yet run against a tenant.

#### Remediation action

[Analyze your on-premises GPOs with Group Policy analytics](https://learn.microsoft.com/intune/intune-service/configuration/group-policy-analytics).

#### Related links

- [groupPolicyMigrationReport resource type](https://learn.microsoft.com/graph/api/resources/intune-gpanalyticsservice-grouppolicymigrationreport?view=graph-rest-beta)

<!--- Results --->
%TestResult%
