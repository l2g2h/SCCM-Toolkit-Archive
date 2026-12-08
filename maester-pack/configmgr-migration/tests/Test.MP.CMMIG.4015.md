Shows, for each Group Policy object imported into **Group Policy analytics**, how many of its settings Intune supports.

This is an information row. It always passes; no pass mark has been decided. It is skipped when nothing has been imported (see MP.CMMIG.4014).

The table lists up to 50 objects, the least supported first, with Microsoft's own readiness word for each. Group Policy object names come from your Active Directory and appear in the result.

Group Policy analytics holds only what someone imported: export each Group Policy object as XML (Group Policy Management console > right-click the object > Save Report) and import it in Intune (Devices > Manage devices > Group Policy analytics).

Why it matters for a migration: this is the direct answer to "do our Group Policy settings have a modern equivalent in Intune?".

Not yet run against a tenant.

#### Remediation action

[Create a settings catalog policy from imported GPOs](https://learn.microsoft.com/intune/intune-service/configuration/group-policy-analytics-migrate).

#### Related links

- [Analyze your on-premises GPOs with Group Policy analytics](https://learn.microsoft.com/intune/intune-service/configuration/group-policy-analytics)

<!--- Results --->
%TestResult%
