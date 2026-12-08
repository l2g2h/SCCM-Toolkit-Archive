Checks whether any enabled Windows device is still **Microsoft Entra hybrid joined**.

- **Passed**: none is.
- **Investigate**: some are; the result gives the count and the share.
- **Skipped**: the directory holds no enabled Windows device objects.

Test MP.CMMIG.3001 shows the same data as plain numbers for every join type; this test gives the answer to "can Active Directory go yet, as far as devices are concerned?".

Why it matters for a migration: a hybrid joined device depends on a domain controller. It cannot be converted in place; it has to be provisioned again as Microsoft Entra joined.

Device names are not listed, because there can be thousands.

Not yet run against a tenant.

#### Remediation action

Plan the move of each device: [Microsoft Entra joined vs. Microsoft Entra hybrid joined in cloud-native endpoints](https://learn.microsoft.com/mem/solutions/cloud-native-endpoints/azure-ad-joined-hybrid-azure-ad-joined).

#### Related links

- [device resource type](https://learn.microsoft.com/graph/api/resources/device)

<!--- Results --->
%TestResult%
