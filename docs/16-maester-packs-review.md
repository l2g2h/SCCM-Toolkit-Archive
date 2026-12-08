# Other Maester packs that touch Intune or devices

Read on 2026-12-08 from the Maester Packs index (https://packs.maester.cloud, a stored copy from 2026-12-07) and from all twelve pack pages that touch Intune or devices. The maintainer asked for this review to see what already exists before more is built here.

**Bottom line: the index lists 27 packs and none covers Configuration Manager, co-management, a move off Active Directory, or Group Policy analytics.** The packs below check how well Intune policies and devices are configured. This repository's pack asks a different question: is the estate ready to move, and does Intune hold a replacement for what the site does.

## Packs whose pages were read

| Pack | What it checks | How it reads | Overlap with this repository |
|---|---|---|---|
| [RKSolutions Intune Anomalies](https://packs.maester.cloud/p/rks.ia) (8 tests) | Per-device problems on Windows: BitLocker key escrowed, local administrator password backed up, compliant, checked in recently, primary user enabled, registered in Autopilot, deprecated settings catalog settings | Graph, device by device. Needs two extra permissions for BitLocker keys and local administrator passwords | "Checked in recently" is close to our `MP.CMMIG.2004`, but ours looks only at co-managed devices. Its Windows LAPS test reads devices; our `4008` reads policy. Complementary |
| [Kage Security Lab: Device Security](https://packs.maester.cloud/p/ksl) (8 tests) | Defender for Endpoint sensor health and onboarding, tamper protection, and Intune device compliance, check-in, encryption and jailbreak | Graph plus Defender advanced hunting (`ThreatHunting.Read.All`) | Compliance and check-in again, for all platforms. Nothing on migration |
| [Microsoft Zero Trust Assessment](https://packs.maester.cloud/p/zta) (364 tests, 44 for Intune) | Microsoft's own Zero Trust Assessment, run through Maester | Needs the ZeroTrustAssessment module and 33 read-only Graph permissions; the index flags it High risk because it carries compiled code | Its page lists no test titles, and mentions none of Configuration Manager, co-management, hybrid join, Autopilot, update rings or Group Policy. Maester's own rubric says to compare severities with it where both rate the same setting; not yet done for our tests |
| [CIS Windows 11 Intune L1](https://packs.maester.cloud/p/jl.cisw11int.l1) (307 tests) | One test per setting of the CIS Intune benchmark for Windows 11 | Reads assigned Intune policy, not device state | None. It answers "are the policies in Intune hardened", which matters after our `4003` has shown that policies exist |

## Benchmark packs by the same author as the CIS Windows 11 pack

Every page says the same thing about itself: one test per benchmark setting; it reads Intune policy through Graph, not devices; a test passes when an assigned policy holds the required value; it does not confirm that devices applied it. Permissions: `DeviceManagementConfiguration.Read.All` and `GroupMember.Read.All`. None overlaps with this repository.

| Pack | Tests | Benchmark | Page read | Link |
|---|---|---|---|---|
| ASD Blueprint Windows Hardening | 336 | ASD Blueprint for Secure Cloud, Windows hardening | Yes | https://packs.maester.cloud/p/jl.asdw11int |
| DoD Windows 11 STIG | 177 | DoD Windows 11 STIG | Yes | https://packs.maester.cloud/p/jl.dodw11int |
| CIS Defender Antivirus | 52 | CIS Intune for Microsoft Defender Antivirus, level 1 | Yes | https://packs.maester.cloud/p/jl.cisdefint.l1 |
| CIS Windows 11 Intune BitLocker | 28 | CIS Intune for Windows 11, BitLocker recommendations | Yes | https://packs.maester.cloud/p/jl.cisw11int.bl |
| CIS Office | 225 | CIS Microsoft Intune for Office, v1.1.0, level 1 | Yes | https://packs.maester.cloud/p/jl.cisoffint.l1 |
| CIS Edge | 99 | CIS Microsoft Intune for Edge, v1.0.0, level 1 | Yes | https://packs.maester.cloud/p/jl.cisedgeint.l1 |
| CIS macOS | 90 | CIS Apple macOS 26 Tahoe Intune, v1.0.0, level 1 | Yes | https://packs.maester.cloud/p/jl.cismacint.l1 |
| CIS iOS | 55 | CIS Apple iOS 26 and iPadOS 26 Intune, v1.0.0, level 1 | Yes | https://packs.maester.cloud/p/jl.cisiosint.l1 |

The CIS Defender Antivirus pack is the natural follow-up to our `MP.CMMIG.4012`: ours says whether an antivirus policy is assigned at all, theirs says whether its settings meet the benchmark.

## What this means for this repository

1. Nothing to remove: no pack duplicates the migration questions.
2. Worth recommending beside ours in an engagement: a benchmark pack for the hardening question, and the anomalies pack for per-device problems. Not yet tried together.
3. Things learned about how packs are published, from these pages:
   - A pack in a subfolder of a repository installs as `Install-MtPack <owner>/<repository>/<folder>`.
   - A pack's code may itself contain dots (test Ids such as `MP.RKS.IA.1001`).
   - Each page states the permissions per test and whether tests are skipped when a licence or permission is missing. Ours should say the same.
4. Open, for the maintainer: whether to recommend other packs by name in this repository's documents.
