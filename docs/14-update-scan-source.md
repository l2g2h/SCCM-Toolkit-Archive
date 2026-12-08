# Windows Update scan source: what to check and how to change it

When the Configuration Manager client leaves a device, the values that told Windows where to look for updates
stay behind. Microsoft's guidance is to set them by policy, not by editing the registry, so this toolkit
**reports** them (device check SCT.DEV.015) and **does not change** them. This page says what the report means
and which policy setting does the change.

## What Microsoft says

- From Configuration Manager 2503 with the hotfix rollup, and 2509, the client no longer sets or removes the
  Windows Update scan source policies. Whoever removes the client owns them.
  Source: https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies
- The scan source policy chooses, per update class (feature, quality, driver, other), whether Windows asks WSUS
  or Windows Update. Its Group Policy name is "Specify source service for specific classes of Windows Updates".
- Configure all four classes or none: a partial configuration is not supported.
- The per-class values only count when the primary switch is present and 1:
  `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU\UseUpdateClassPolicySource`.
- "Editing the registry to change the behavior of update policies isn't recommended." Use Group Policy or the
  configuration service provider policy.
  Source: https://learn.microsoft.com/windows/deployment/update/wufb-wsus

## What SCT.DEV.015 reports

| Finding | Meaning |
|---|---|
| Warning: only some of the 4 update classes have a scan source set | Unsupported partial configuration |
| Warning: all four set, primary switch not 1 | Windows ignores the per-class values |
| Warning: every update class is pointed at a WSUS server | The device will keep asking a server that may be going away |
| Info: a WSUS server is set; n of 4 classes are switched to Windows Update | A mixed, supported configuration |
| Info: no WSUS server is set by policy | Nothing left behind |

The values read: `WUServer`, `AU\UseWUServer`, `AU\UseUpdateClassPolicySource`, and the four
`SetPolicyDrivenUpdateSourceFor...Updates` values (0 = Windows Update, 1 = WSUS).

## How to change it (by policy)

### Intune (devices that Intune manages)

Intune admin center (https://intune.microsoft.com) > **Devices** > **Windows** > **Configuration** > **Create** >
**New policy** > Platform **Windows 10 and later** > Profile type **Settings catalog**. In the settings picker
search for `Policy Driven Update Source` and add all four settings (feature, quality, driver, other); set each
to Windows Update. The four policies are `Update/SetPolicyDrivenUpdateSourceForFeatureUpdates`,
`...ForQualityUpdates`, `...ForDriverUpdates`, `...ForOtherUpdates`.
Source: https://learn.microsoft.com/windows/client-management/mdm/policy-csp-update
(The exact wording of the settings in the picker was not checked in a tenant.)

An Intune update ring assigned to the device is what then governs deferrals and deadlines.

### Group Policy (devices still joined to Active Directory)

Group Policy Management > edit the policy > **Computer Configuration** > **Administrative Templates** >
**Windows Components** > **Windows Update** > **Manage updates offered from Windows Server Update Service** >
**Specify source service for specific classes of Windows Updates** > Enabled, and choose Windows Update for all
four classes. In the same folder, **Specify intranet Microsoft update service location** is the setting that
holds the WSUS address; set it to Not Configured once nothing should use WSUS.

## Order of work

1. Run the device check on a sample of devices and read SCT.DEV.015.
2. Put the Intune or Group Policy setting in place for a pilot group.
3. Run the check again on the pilot: all four classes should read Windows Update with the primary switch on.
4. Only then remove the client from those devices.
