# Device-side plan: readiness checks and change scripts

Status: **research only. Nothing on this page is built.** It records what was read on 2026-12-07 so the maintainer can decide the shape before any code is written. Everything else in this repository runs against the site or the tenant; this is the part that would run on each Windows device.

Sources: Microsoft Learn (linked where used) and a reading of how community client health and client removal tools work. Ideas only; no code was copied. Licence notes for those tools are in [06-sources-and-licences.md](06-sources-and-licences.md).

## Part 1: checks on the device

### How tools of this kind are built

Every client health tool that was read has the same shape:

- One script or module, plus **one settings file** in which each check has its own on/off switch and each repair has its own on/off switch.
- A way to run **checks only**, without any repair.
- Run **daily as SYSTEM** by a scheduled task. The task is put in place by Group Policy, by Configuration Manager itself, or by Intune.
- Results go to a local log, and optionally to a file share, a database or a web service so they can be read centrally.

They exist to keep the Configuration Manager client working. This project has the opposite aim: to know whether a device is ready to be managed without that client. So the list below is split in two.

### Candidate checks: is this device ready to lose its client?

| Candidate | What it would read on the device | Why it matters |
|---|---|---|
| Enrolled in Intune | MDM enrollment state (`dsregcmd /status`, enrollment registry keys) | A device that is not enrolled before its client is removed is unmanaged |
| Join state | `dsregcmd /status`: Entra joined, hybrid joined, domain joined only | Domain-only devices cannot enrol by themselves |
| Co-management workloads as the device sees them | The client's co-management state (the workload number the site sends) | The site's intent and the device's state can differ |
| Intune management extension present and running | Service state | Win32 apps and scripts from Intune need it |
| Last successful Intune sync | Device management event log | A device that has not synced recently will not receive the removal either |
| Windows Update scan source | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`: `WUServer`, `AU\UseWUServer`, `AU\UseUpdateClassPolicySource`, the four `SetPolicyDrivenUpdateSourceFor*` values | Left-over WSUS settings keep a device scanning a server that no longer exists. A partial set of the four values is its own fault |
| BitLocker recovery key escrowed to Entra ID | BitLocker protector state and the backup event | Keys held only in the site database are lost with it |
| Pending restart | The usual restart-pending registry locations | An uninstall on a device waiting for a restart is unreliable |
| Free space on the system drive | Disk free space | Low space breaks both uninstall and the first Intune app installs |
| Client present, and its version | Service `CcmExec`, client version | Baseline for "before and after" |
| Assigned site and management point reachable | Client assignment | Explains a client that will never receive a removal deployment |
| Client certificate state | The client's self-signed or PKI certificate | Mentioned by the newest tool; only relevant while the client stays |

### Classic client health checks (keep the client working)

These are what the community tools mostly do. They matter while co-management lasts and stop mattering at cutover: WMI repository health, client services running and set to start, BITS, DNS registration, client cache size, client log size, hardware inventory age, policy retrieval working, provisioning mode stuck on, state messages stuck, software update agent handler, missing updates, admin share present, drivers in a fault state, and time since last restart.

Each of these comes with a repair in the community tools (rebuild WMI, reinstall the client, reset services). None of that belongs in an assessment toolkit unless the maintainer wants it.

### What Microsoft documents about the update scan source

- The scan source policy has one primary switch, `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU\UseUpdateClassPolicySource`, and four category values under `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` (`SetPolicyDrivenUpdateSourceForDriverUpdates`, `...ForFeatureUpdates`, `...ForOtherUpdates`, `...ForQualityUpdates`); 1 = WSUS, 0 = Windows Update. All four must be set together: Windows Update does not support a partial set. Source: https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies
- `UseWUServer` being present or absent does not by itself tell where Windows updates come from. Same source.
- Microsoft advises setting these through Group Policy or the policy CSP rather than writing the registry. Source: https://learn.microsoft.com/windows/deployment/update/wufb-wsus

That last point is why a "clean up the scan source" script needs care: reading the values is safe, but the supported way to change them is policy, not a registry edit.

## Part 2: scripts that change a device

Decided by the maintainer on 2026-12-05: drafts only until tested in a lab, and in more than one form (an Intune detect-and-remediate pair, a script with `-WhatIf` for use without Intune, and other methods the community uses).

### Removing the Configuration Manager client

**The supported step** is one command: `CCMSetup.exe /uninstall`, run as an administrator from `%windir%\ccmsetup`. It shows nothing on screen; success is read from `%windir%\ccmsetup\logs\CCMSetup.log`, and a script can wait with `Wait-Process CCMSetup`. Since version 2111 the uninstall also removes the client bootstrap. Microsoft also says not to delete the device record in the console as a way of removing a client. Source: https://learn.microsoft.com/intune/configmgr/core/clients/manage/manage-clients#uninstall-the-client

**What community scripts add around it** (none of this is documented by Microsoft as required):

1. Stop the client services first.
2. Run the uninstall and wait for it.
3. Remove what the uninstall can leave behind: the client and setup folders, the client's service and software registry keys, the client's WMI namespaces, the self-signed SMS certificates, the client's identity file, and scheduled tasks the client created.
4. Check that the service and the setup file are gone.
5. Trigger an Intune sync so the device reports in under its new management.

Step 3 is where these scripts differ and where the risk is. Removing WMI namespaces and registry keys by hand is not a supported operation, and on a healthy client the uninstall already removes most of it.

**How the community delivers it**

| Delivery | How it works | Fits when |
|---|---|---|
| Intune Remediations pair | A detection script exits 1 when the client is present; the remediation script removes it; Intune reruns detection | Devices are already enrolled in Intune. The common choice for moving co-managed devices to Intune only |
| Configuration Manager itself | A package, task sequence or script run from the site that uninstalls the client | The site still exists and can still reach the device. Microsoft's own page describes deploying a package for this |
| Scheduled task from Group Policy | A startup or daily task as SYSTEM that runs the script from a share | Domain-joined devices that are not yet in Intune; needs line of sight to a share |
| By hand | An administrator runs the script on one device | Stragglers and troubleshooting |

**Preconditions a removal script should refuse to run without** (proposal; the maintainer decides): the device is enrolled in Intune; automatic client push and software update-based client installation are off at the site (the site checks SCT.CLIENT.001 and SCT.CLIENT.004 report these), otherwise the client comes straight back; no restart is pending.

### Cleaning up the Windows Update scan source

Reading and reporting is safe (Part 1). Changing it is a policy job: an Intune update ring or Group Policy sets the four category values and the primary switch together. A script that deletes left-over WSUS values from the registry works against Microsoft's advice above and can leave a partial configuration. If a script is wanted at all, the safer shape is "detect and report, and remove only values that no policy currently sets".

### Application inventory export for repackaging

A read-only export from the site (application, deployment types, install and uninstall commands, detection method, content source path, deployed or not). It changes nothing, so it belongs with the assessment rather than here; listed because it was grouped with the change scripts earlier.

## Decisions this page is waiting for

1. Device-side checks: readiness checks only, or the classic health checks too? Checks only, or repairs as well?
2. How results from many devices are brought together (a file share, Intune's own remediation output, or nothing central).
3. Client removal: which delivery forms first, and how much clean-up beyond the supported uninstall.
4. Scan source: report only, or a change script despite Microsoft's advice to use policy.
