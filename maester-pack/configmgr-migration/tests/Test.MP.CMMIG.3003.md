Looks for an Intune policy that turns on **cloud Kerberos trust** for Windows Hello for Business, and checks that it is assigned.

It reads two places: the settings of every Windows settings catalog policy (the setting is "Use Cloud Trust For On Prem Auth") and the OMA-URI rows of custom profiles (`./Device/Vendor/MSFT/PassportForWork/{TenantId}/Policies/UseCloudTrustForOnPremAuth`).

- **Passed**: at least one such policy is assigned.
- **Investigate**: none was found, or none is assigned. That is not a failure by itself, because Group Policy can turn the same thing on, Group Policy wins over Intune where both set it, and Graph cannot see Group Policy.
- **Investigate**: the read failed (the text says why).

What this test cannot see: the Microsoft Entra Kerberos server object in Active Directory, Group Policy, and whether a device really got its ticket. Device check `SCT.DEV.019` in the same repository reads the last one (`dsregcmd /status`, line `CloudTgt`).

Why it matters for a migration: devices that become Microsoft Entra joined still need to reach file shares and applications that sign in with Active Directory. Cloud Kerberos trust is Microsoft's recommended way to give Windows Hello for Business users that access without a certificate authority.

Not yet run against a tenant.

#### Remediation action

[Cloud Kerberos trust deployment guide](https://learn.microsoft.com/windows/security/identity-protection/hello-for-business/deploy/hybrid-cloud-kerberos-trust).

#### Related links

- [Microsoft Entra Kerberos: verify that a device has a partial ticket](https://learn.microsoft.com/entra/identity/authentication/kerberos)
- [PassportForWork CSP](https://learn.microsoft.com/windows/client-management/mdm/passportforwork-csp)

<!--- Results --->
%TestResult%
