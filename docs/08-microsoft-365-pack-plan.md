# Plan: the Microsoft 365 side (a Maester pack)

Status (2026-12-04): **the pack holds twenty-two tests, all four groups below** (row 9 excepted), in [maester-pack/configmgr-migration](../maester-pack/configmgr-migration/README.md), run with `Invoke-CmMigrationPack.ps1`. Nothing has been run against a tenant. The pack's README has the table of what each test returns.

Decided for the pack: it lives in this repository; **one pack with one code, `CMMIG`, and themes as number ranges** (1xxx enrollment, 2xxx co-management, 3xxx join state, 4xxx replacement coverage); limits of 21 days without an Intune sync and 90 days without an Entra sign-in.

## Why a second piece

The module in this repository reads the on-premises site. Half of a move to co-management or to Intune only is visible only from the cloud: are devices actually enrolled, which workloads does Intune think it owns, and does Intune hold a replacement for what the site does today. None of that can be read from the SMS Provider.

The decision ([05-decisions.md](05-decisions.md)) is to build that half as a pack for [Maester](https://github.com/maester365/maester) (MIT, built on Pester), because Maester already provides sign-in to Microsoft Graph, a results file, an HTML report and a community.

## What Maester already tests for Intune (read from its repository on 2026-12-04)

Maester ships 48 Intune tests (`tests/maester/intune`, Ids `MT.1053` to `MT.1251` with gaps) and 8 more in its ASD set. By area:

| Area | Tests | What they cover |
|---|---|---|
| Tenant administration | MT.1053, 1092 to 1101, 1103, 1105 | Device clean-up rule, Apple and Android connectors and tokens, multi admin approval, certificate and threat defense connectors, diagnostic data and logs, branding, role group protection, MDM authority |
| Device compliance | MT.1054, 1214 to 1216, 1228 to 1237 | The built-in "no policy = not compliant" setting, and macOS, iOS and Android compliance settings |
| Device configuration | MT.1102 | Feature update policies must not point at builds out of support |
| Endpoint security | MT.1123, 1177 to 1180 | BitLocker, Windows LAPS, attack surface reduction rules, App Control, managed installer |
| Device enrollment | MT.1217 | macOS LAPS on Apple enrollment profiles |
| App protection | MT.1238 to 1251 | iOS and Android app protection policies |

**The gap:** nothing in Maester looks at co-management, Windows enrollment readiness, Windows compliance policies, Windows update rings beyond MT.1102, Windows Autopilot, Win32 app coverage, or the join state of Windows devices. That is exactly the migration question, so a pack does not duplicate upstream.

## What a pack is, in Maester's terms

(From the maintainer's other pack project, which has been through two tenant runs.)

- An **installed-style pack** lives in its own folder with its own Ids, `MP.<CODE>.<n>`, and is run with `Invoke-MtTest -Path <pack folder>` after signing in with `Connect-Maester`.
- Maester's validator rejects a pack folder that has top-level code or computed imports, so the pack sits in a **subfolder**, and any run script sits outside it.
- A row can be a **thin wrapper** around an existing Maester test: it runs Maester's own test and reports its result under the pack's Id. Use this wherever Maester already has the check, so the logic is not copied.
- Rows can be tagged as manual or information-only where Graph cannot answer.

## Proposed rows

Twenty-three candidates. "Wrap" = a thin wrapper around the named Maester test. "New" = new code. Graph paths are to be confirmed.

### A. Can Windows devices enroll? (built: MP.CMMIG.1001 to 1005)

| # | Row | Kind | Would read |
|---|---|---|---|
| 1 | MDM authority is Intune | Wrap MT.1105 | |
| 2 | Automatic MDM enrollment is on for the users who need it (MDM user scope is not None) | New | Mobility (MDM) policy for Microsoft Intune and its scope |
| 3 | Enrollment restrictions allow Windows (MDM) and personal devices are handled as intended | New | Device enrollment configurations (platform restrictions) |
| 4 | The device limit per user does not block enrollment | New | Device enrollment configurations (limit) |
| 5 | An Enrollment Status Page is configured for Windows | New | Device enrollment configurations (Windows 10 Enrollment Status Page) |

### B. Co-management as Intune sees it (built: MP.CMMIG.2001 to 2005; row 9 is 2005, information only)

For rows 6 to 8 and 10 the Graph properties were confirmed on Microsoft Learn on 2026-12-04 (`configurationManagerClientEnabledFeatures` with its six workloads, `configurationManagerClientHealthState` and its six states).

| # | Row | Kind | Would read |
|---|---|---|---|
| 6 | Windows devices by management agent: Intune only, co-managed, tenant-attached only | New, information | Managed devices: `managementAgent` |
| 7 | Workloads per co-managed device, counted: which workloads Intune owns on how many devices | New, information | Managed devices: `configurationManagerClientEnabledFeatures` |
| 8 | Configuration Manager client health as reported to Intune | New | Managed devices: `configurationManagerClientHealthState` |
| 9 | A co-management settings policy exists for Autopilot devices, if Autopilot into co-management is planned | New | Co-management authority configuration in device enrollment configurations |
| 10 | Co-managed devices that have not checked in with Intune recently | New | Managed devices: `lastSyncDateTime` |

Row 7 pairs with on-premises check SCT.COMGMT.002: the site says which workloads are *switched*; Intune says which workloads each device has *actually picked up*.

### C. Join state (the AD DS question) (built: MP.CMMIG.3001 to 3005)

| # | Row | Kind | Would read |
|---|---|---|---|
| 11 | Windows devices by join type: Microsoft Entra joined, hybrid joined, registered | New, information | Entra devices: `trustType` |
| 12 | Stale Windows device objects (no sign-in for N days) | New | Entra devices: `approximateLastSignInDateTime` |
| 12a | Cloud Kerberos trust for Windows Hello for Business is turned on by an assigned policy (built 2026-12-08: 3003) | New | Settings catalog policy settings and custom profile OMA-URI rows; Investigate when none, because Group Policy is not visible to Graph |

| 12b | Users synchronised from Active Directory, counted (built 2026-12-08: 3004) | New, information | `organization` and `users` filtered on `onPremisesSyncEnabled` |
| 12c | No enabled Windows device is still hybrid joined (built 2026-12-08: 3005) | New | Entra devices: `trustType` |

Row 11 pairs with on-premises check SCT.JOIN.001. Row 12a pairs with device check SCT.DEV.019, which reads the ticket on the device (`dsregcmd /status`, `CloudTgt`).

### D. Does Intune hold a replacement for what the site does? (built: MP.CMMIG.4001 to 4016)

| # | Row | Kind | Would read |
|---|---|---|---|
| 13 | Devices with no compliance policy are marked not compliant | Wrap MT.1054 | |
| 14 | At least one Windows compliance policy exists and is assigned | New | Device compliance policies, Windows, and their assignments |
| 15 | Windows configuration profiles exist and are assigned | New, information | Device configurations and settings catalog policies for Windows |
| 16 | Update rings (or Windows Autopatch groups) exist and are assigned | New | Windows update for business configurations and assignments |
| 17 | Feature update policies do not reference builds out of support | Wrap MT.1102 | |
| 18 | Win32 apps exist and are assigned (count, to set against SCT.REPL.001 and SCT.REPL.010) | New, information | Mobile apps of type Win32 and assignments |
| 19 | BitLocker is configured | Wrap MT.1123 | |
| 20 | Windows LAPS is configured | Wrap MT.1177 | |
| 21 | Attack surface reduction rules are configured | Wrap MT.1178 | |
| 22 | Windows Autopilot deployment profiles exist and are assigned | New | Autopilot deployment profiles and assignments |
| 23 | Device clean-up rule is configured | Wrap MT.1053 | |
| 24 | A Windows antivirus policy exists and is assigned (built 2026-12-08: 4012; pairs with SCT.REPL.009) | New | Settings catalog policies of template family `endpointSecurityAntivirus` |
| 25 | PowerShell scripts and Remediations, counted (4013; pairs with SCT.REPL.013) | New, information | `deviceManagementScripts`, `deviceHealthScripts` |
| 26 | Group Policy objects imported into Group Policy analytics (4014) | New | `groupPolicyMigrationReports` |
| 27 | Share of settings Intune supports per imported object (4015; pairs with SCT.REPL.004) | New, information | the same reports: `supportedSettingsPercent` |
| 28 | Settings with no Intune equivalent, counted (4016) | New, information | the same reports |

Rows 16, 18 and 22 are the cloud counterparts of software update points and automatic deployment rules (SCT.SUP.001, SCT.SUP.002), applications and packages (SCT.REPL.001, SCT.REPL.010), and task sequences (SCT.REPL.003).

## A later piece: one combined view

Both halves write a results file (`results.json` here, Maester's results JSON there). A small script could read both and print the pairs side by side (site says / Intune says) for workloads, join state, apps and updates. Not planned in detail yet.

## Decisions

1. **Where the pack lives.** Decided: a subfolder of this repository.
2. **The pack's code and name.** Decided: code `CMMIG`, Id `l2g2h.configmgr-migration`, themes as number ranges.
3. **Which group first.** Decided: B and C (built).
4. **Permissions.** For groups A and D, still open: The rows above should need only read permissions (managed devices, device management configuration, service configuration, apps, and directory devices). The exact Graph permission names are to be confirmed, and whether Maester's standard sign-in already requests them.
5. **A test tenant.** The lab kit used for the on-premises side has no tenant, so pack rows can be unit tested but not proven until a tenant with Intune is available.
