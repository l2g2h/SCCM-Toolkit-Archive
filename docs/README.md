# SCCM-Toolkit documentation

Written so that someone who has never seen this project, including the maintainer a year from now, can pick it up without the conversations that produced it.

| Page | Answers |
|---|---|
| [01-overview.md](01-overview.md) | What this is, who it is for, why it exists, what it deliberately is not |
| [02-using.md](02-using.md) | How to run it, what access it needs, what comes out, how to read the output |
| [03-checks.md](03-checks.md) | Every check: what it reads, how it decides, why it matters |
| [04-maintaining.md](04-maintaining.md) | How to add or change a check, test, release, and the traps already hit |
| [05-decisions.md](05-decisions.md) | The design decisions, when they were made and why |
| [06-sources-and-licences.md](06-sources-and-licences.md) | Where the ideas came from, and the rules for reusing other people's code |
| [07-status-and-roadmap.md](07-status-and-roadmap.md) | What is verified, what is not, what is held, what comes next |
| [08-microsoft-365-pack-plan.md](08-microsoft-365-pack-plan.md) | The Intune and Microsoft Entra half, as a Maester pack: what Maester already tests, the gap, 23 proposed rows, which are built |
| [09-device-side-plan.md](09-device-side-plan.md) | Research only, nothing built: readiness checks on the device, client removal, update scan source clean-up, and how the community delivers them |
| [10-device-checks.md](10-device-checks.md) | The device module: 16 checks, five repairs that run only when named, settings, results, and files for Intune, Configuration Manager and Group Policy |
| [11-walkthrough.md](11-walkthrough.md) | Start to finish for the device module: one PC, repairs, files for Intune, Configuration Manager and Group Policy, gathering results, removal. With click paths |
| [12-lab-test-plan.md](12-lab-test-plan.md) | Copy-and-paste test plan for a throwaway lab: what to run, what to look for, what to keep |
| [13-word-export.md](13-word-export.md) | The Word document of an assessment, where its writer is copied from, and the rule that keeps the copies in step |
| [14-update-scan-source.md](14-update-scan-source.md) | Windows Update scan source: what the device check reports and which Intune or Group Policy setting changes it |
| [15-engagement-checklist.md](15-engagement-checklist.md) | Checklist for using the toolkit at a customer: what is safe today, before, during, after |
| [17-report-scenarios.md](17-report-scenarios.md) | The three report sets (site, co-management, Intune alone) and what to look at again after more runs |
| [18-site-documentation.md](18-site-documentation.md) | The site listed object by object, as the starting point of a migration: what is written, how to read it, how to add a listing |
| [../maester-pack/configmgr-migration/README.md](../maester-pack/configmgr-migration/README.md) | The pack itself: its tests, how to run it, how it is built, how to add a test |

Also in the repository root: [README.md](../README.md) (short start page), [CONTRIBUTING.md](../CONTRIBUTING.md), [CHANGELOG.md](../CHANGELOG.md), [LICENSE](../LICENSE).

Help is also built into the module. After `Import-Module .\src\SccmToolkit\SccmToolkit.psd1`:

```powershell
Get-Command -Module SccmToolkit          # every command
Get-Help Invoke-SctAssessment -Full      # full help for one command
Get-Help Test-SctClientPush -Full        # what one check reads, how it decides, why
Get-SctCheck                             # the list of checks with priority
```
