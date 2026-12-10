# Decisions and why

Newest first. Each entry says what was decided, by whom, and the reason, so a later change can be weighed against it instead of rediscovering it. "Maintainer" is the repository owner. Entries marked **convention** were chosen by the assistant while building and have not been explicitly approved; they are the first things to question.

## 2026-12-10

- **Site documentation, layout** (maintainer): a page per group with a front page; the fields needed to rebuild or decide on the page and every property in the data files; written on every assessment run, with `-NoDocumentation` to skip.
- **Release and pack listing** (maintainer): the release tagged `v0.1.0-preview.1` was changed from a pre-release to a full release so that Maester's pack index and `Install-MtPack` see it (both ignore pre-releases), and the pack was published to packs.maester.cloud with the code `CMMIG`. The release notes keep the warning that nothing is proven on a production site yet.

## 2026-12-09

- **What the repository says about other projects.** Pages that review or compare other people's tools are kept outside the repository (two were removed). The sources and licences page ([06-sources-and-licences.md](06-sources-and-licences.md)), the credit lines in checks ("Idea from ...; no code copied") and the notes that say where a default number came from **stay**: they are the public record that ideas were used and nothing was copied, and several mark a check as resting on something Microsoft does not document. Earlier versions in the history are left as they are.
- **"What to do" texts for site findings.** The maintainer reviewed and set all 26, one check at a time. The common thread of the choices: write for a site that is being **migrated or retired** (fix what the move depends on, do not repair what is about to be removed, say where Intune takes over, for example by delivering the client), and be firm on security items (remove the network access account, turn on Enhanced HTTP and the signing options now, turn PXE off where Autopilot provisions devices). A text is changed only on the maintainer's word.
- **Site documentation is to reach the level of a full "list everything" document**, as the starting point of a migration (maintainer). All four groups are in the first round: what must be rebuilt in Intune (applications with deployment types and detection, packages, task sequences with steps, scripts, baselines and items, endpoint protection policies); who gets what (collections with rules, deployments, maintenance windows, client settings with every value); Windows updates (update point settings, update groups, deployment packages, automatic deployment rules, servicing plans); the site itself (features, update history, roles and distribution points with settings, boundaries and boundary groups in full, discovery settings, security roles). New code; nothing copied. Roadmap item 15.
- **Maester's own report** is an opt-in: `Invoke-CmMigrationPack.ps1 -MaesterReport`. Off by default, telemetry off. The usual route for a Maester pack (install from a release, then run Maester) is in the pack's README.

## 2026-12-05

**Superseded on 2026-12-07 for the access case: since 0.14.0 a check the account lacks access for is `Investigate` ("Could not run: ..."), the same as in the pack; `Skipped` means nothing to judge.** (Maintainer.) The earlier decision read: **On-premises status words: `Skipped` stays for "the account lacks access"; `Error` becomes `Investigate`.** (Maintainer.) `Investigate` means the check could not read what it needs or something went wrong in it, so a person has to look; it says nothing about the site. Both halves of the toolkit now use Investigate for "could not judge". One difference remains and is the maintainer's to settle: in the pack a missing *permission* also ends as Investigate, while on-premises missing *access* ends as Skipped.

**Pack tests that ran and found devices or settings with a problem keep `Investigate`.** (Maintainer.) Broken clients, devices not syncing, stale objects, a restriction that blocks Windows: a person has to look at the list before anything is certain.

**The combined view of both halves is one self-contained HTML page.** (Maintainer.) Not built yet.

**Scripts that change things are to be written in several forms.** (Maintainer.) An Intune detect-and-remediate pair, a script with `-WhatIf` for use without Intune, and whatever other method the community uses (Group Policy is to be looked at). Not built yet; drafts only until tested in a lab.

## 2026-12-04

**Pack verdict rule: could not run = Investigate; ran and nothing configured = Failed.** (Maintainer; replaces two earlier answers of the same evening, "a missing replacement ends as Investigate" and "skip the test without the permission".) A test that cannot run because a permission is missing or something went wrong ends as Investigate with the reason: it says nothing about the tenant. A test that ran and found nothing configured fails. Built as one helper, `Add-CmMigrationCouldNotRun`, called from every test's catch. *Assigned* means any include assignment (All users, All devices or a group); an exclusion alone does not count. Tests that run an existing Maester test show Maester's verdict when it ran. Still open: how tests that found devices with a problem should end (Investigate today), and how count rows report (deferred until a report from a real tenant has been seen). Whether the same rule should replace `Skipped` and `Error` in the on-premises module has not been asked.

**The Microsoft 365 half is one Maester pack in this repository, code `CMMIG`, with themes as number ranges.** (Maintainer.) One install and one run, like the maintainer's other pack; the range tells the theme (1xxx enrollment, 2xxx co-management, 3xxx join state, 4xxx replacement coverage). Folder `maester-pack/configmgr-migration`.

**Pack limits: 21 days without an Intune sync, 90 days without an Entra sign-in.** (Maintainer.) Set in one helper, `Get-CmMigrationLimit`.

**Before any limit or convention is chosen, look at what the reference tools do and report it.** (Maintainer, standing.) The maintainer then decides. Applies to the module and the pack.

**Count rows in the pack pass with severity Info and the numbers; rows where a person must act use Investigate.** (**Convention**, provisional.) This is how Maester's own information tests and the maintainer's other pack behave. The maintainer asked for the comparison with the reference tools and has not confirmed this yet; it is one attribute and one return value per test to change.

**Each check carries a "verified on a live site" marker, separate from "documented by Microsoft".** (Maintainer.) One word was covering two different questions. `Verified` and `VerifiedOn` come from `$script:SctVerifiedTable`, which is empty until the first live run; reports say how many checks are unverified.

**One command runs everything and writes into `.\Output\<time stamp>\`.** (Maintainer.) `Invoke-SccmAssessment.ps1` follows the same pattern as the maintainer's other assessment projects: numbered steps shown as they happen, requirements checked first, results in an Output folder where the script is run, and that folder kept out of Git.

**Extensive documentation and commented code are part of every change.** (Maintainer.) The knowledge behind the project must live in the repository, not in the conversations that produced it. Every check carries full help; every design choice lands on this page.

**Checks that need more than read-only access run in the same run and are skipped when access is denied.** (Maintainer.) Some hardening checks need local administrator rights on a site server or access to SQL Server. They will be part of the normal run and report "not assessed" when the account lacks the access, instead of being a separate script. Not built yet; the status word for "not assessed" is still to be chosen.

**Build security hardening checks, site operations health checks and results output.** (Maintainer.) All three wanted; done in pull requests 6, 7 and 8.

**Every result row carries a Priority.** (Maintainer.) So a report can put the important things first. The rule for High/Medium/Low is a **convention**: High = Microsoft documents it as blocking a cutover, or it is a named attack path in Misconfiguration Manager; Medium = needs a replacement or cleanup decision; Low = context.

**Checks that read undocumented data are built now and marked unconfirmed.** (Maintainer.) Waiting for a lab would have stopped the work. Each such check is marked `DataSource = Undocumented`, says NOT VERIFIED in its help, and the report labels it. They get corrected from the first live run.

**Count checks report `Info` with the numbers.** (Maintainer.) "412 applications" is neither good nor bad; the toolkit reports the count and leaves the judgement to the person planning the migration.

**Copyright line: "Copyright (c) 2026 SCCM-Toolkit contributors".** (Maintainer.) Fits a project meant for reuse and outside contributions better than a personal name.

**The check list comes before the checks.** (Maintainer.) A list of 42 candidate checks in four groups (cutover blockers, cloud attach readiness, site inventory, what must be replaced) was written and prioritised first; checks are built from it, high priority first. Check Ids follow that list, which is why the numbers have gaps.

**Tests must run on Windows PowerShell 5.1 and PowerShell 7.** (Maintainer.) Site servers have 5.1; administrators' machines increasingly have 7. GitHub Actions runs the unit tests under both on every push.

**Names: module `SccmToolkit`, function prefix `Sct`, check Ids `SCT.<AREA>.<nnn>`.** (Maintainer approved the assistant's proposal.) Short, searchable, and unlikely to clash with the official ConfigurationManager module (`CM` prefix).

**Read the site through the SMS Provider over CIM.** (Maintainer, from options given.) No dependency on the console or its PowerShell module, works remotely, works in 5.1 and 7, and can be given a read-only role. The alternative, direct SQL queries, needs database rights and breaks more easily between versions.

**Pester is optional for running checks.** (**Convention**, explained to the maintainer.) Each check is a plain function that returns a row; a small Pester file (`checks/Site.Assessment.Tests.ps1`) presents the same run as tests. Reason: a site server often has no Pester 5 and no internet access, and a locked-down customer server should not need anything installed. Pester is required only for the project's own unit tests.

**Product shape: split.** (Maintainer.) On-premises checks are this project's own MIT PowerShell module. The Microsoft 365 side (Intune, the cloud half of co-management, Microsoft Entra ID) will be a Maester pack, because Maester is MIT, is built on Pester, already handles sign-in and reporting, and has a community. Scripts that change things (migration, cleanup) are kept separate from both. Reasons against one combined tool: Maester has no connection to an on-premises site, and mixing read-only checks with change scripts makes "is this safe to run?" harder to answer.

**Reuse of existing tools is decided piece by piece, when it matters.** (Maintainer.) The aim is an MIT foundation, working with the community instead of rewriting everything. When a piece would build on an existing tool (PSAppDeployToolkit, GPOZaurr, Testimo, IntuneManagement, OpenIntuneBaseline), its licence and fit are looked at then.

**Licence: MIT.** (Maintainer.) It allows commercial use, reuse inside a company, and shipping to customers, and asks only that the notice is kept. It is the licence Maester uses.

**Code from scripts with no licence or a share-alike licence is never copied.** (Maintainer.) The idea is re-implemented in new code. See [06-sources-and-licences.md](06-sources-and-licences.md).

**Nothing that identifies a customer, a person or a tenant ever goes into GitHub.** (Maintainer.) This covers files, sample data, commit messages, branch names, pull request text and logs. Test data uses Contoso and Fabrikam.

**Every change is its own pull request, merged by the maintainer.** (Maintainer.) Small, reviewable steps with a record of what changed and why.

## Decided 2026-12-04: what to do when a check lacks access

**The run tests access once at the start, warns on screen naming the checks it will skip and why, carries on, and gives each skipped check a row with status `Skipped` and the reason.** (Maintainer, after asking what the reference tools do.) The word is `Skipped` because Pester and Maester use it, so both halves of a migration report read alike. The report shows the count at the top; the run script repeats it at the end. Built in 0.10.0 (`Test-SctAccess`, `$script:SctRequiresTable`). What the reference tools do (read from their code on 2026-12-04, nothing copied):

| Tool | What it does without the access it wants |
|---|---|
| cmhealth, CMHealthCheck (MIT) | Refuse to start: `#requires -RunAsAdministrator` |
| HealthCheckToolkit Community (GPL) | Writes "[Not Administrator]" to its log and carries on; affected data is simply missing from the report |
| SQL Server First Responder Kit, `sp_Blitz` (MIT) | Tests its permissions up front when the login is not sysadmin, skips the checks it cannot run, and carries on |
| Testimo (licence unconfirmed) | Has a `Skipped` result, counted and coloured separately in its report |
| Maester (MIT) | A test can end as `Skipped` with a reason; the report shows skipped tests apart from passed and failed |

The toolkit follows `sp_Blitz` and Maester. Refusing to start loses every check that would have worked; carrying on silently leaves a gap nobody notices.

## Decisions waiting for the maintainer (as of 2026-12-07)

Nothing below is built past the point where it would need the answer.

| Question | What is built now | What other tools of this kind do |
|---|---|---|
| Should any of the checks added in 0.12 warn or fail? | DECIDED 2026-12-07 and built in 0.13.0: plain HTTP = Fail; software update-based client install on, WSUS without SSL, discovery accounts, Heartbeat Discovery off, signing or SHA-256 off = Warning; inventories and counts stay Info. Encryption off = Warning too (it is the product default, so most sites will show it) | Rule-based health check tools give every rule a class (warning or error), a criticality and an on/off switch. They judge Heartbeat off, signing and encryption off, and account use. Security audit tools treat plain HTTP and missing PKI as findings. No tool has a rule for update-based client install or WSUS SSL; those two rest on Microsoft's documentation. Inventory rows are never judged |
| Layout of the combined page | Topics side by side, then both full lists; each side's own status words; no score | No tool found shows a site beside a tenant; single-page HTML reports with the findings first are the common form |
| Check Ids that differ from the agreed check list | DECIDED 2026-12-07: the Ids stay as built; the planning list was changed to match (packages SCT.REPL.010, automatic deployment rules SCT.SUP.002, administrative users SCT.SEC.003; the planned Run Scripts check moves to SCT.REPL.013) | One tool with the same scheme renumbered early and then froze; the others use running numbers or names |
| What device-side checks are for, and whether they repair | DECIDED 2026-12-07, not built yet: readiness checks AND classic client health checks, including co-management, join state and certificates; repairs are included but each runs only when specifically asked for (off by default, a switch per repair); the repair code lives in this public repository | One script or module plus one settings file where each check and each repair has its own switch, and a "checks only" switch; run daily as SYSTEM by a scheduled task; results to a file, a share, a database or a web service |
| Format of the site documentation export | Not started | Either one formatted HTML file laid out like the console, or collect to files first and build Word, Excel or HTML from them |
| First change script and its delivery forms | Not started; forms decided on 2026-12-05 (an Intune detect-and-remediate pair, a script with `-WhatIf`, others after research) | Client removal is delivered as an Intune detect-and-fix pair, as a scheduled task put in place by Group Policy, by Configuration Manager itself while it still exists, or by hand |
| A missing permission is Investigate in the pack and Skipped on-premises | DECIDED 2026-12-07: both Investigate (built in 0.14.0). Skipped now only means nothing to judge | Both words are in use across tools for this case |

## Choices made in the two drafts of 0.14.0 (for the maintainer to confirm or change)

Both commands were built as drafts while the maintainer was away. None of these choices is settled.

| Draft | Choice made | The other ways it could go |
|---|---|---|
| `Export-SctVerificationSheet` | Output is one Markdown file | HTML like the reports; a CSV to fill in Excel; a fifth file written by every run |
| | Unverified checks first, then by area | Same order as the report (findings that need attention first) |
| | Console paths live in a table in the module (`$script:SctConsoleTable`) | In each check's help; in a separate data file |
| | A separate command, not part of `Invoke-SccmAssessment.ps1` | Written automatically with every run |
| `Export-SctApplicationInventory` | One row per deployment type | One row per application with the deployment types nested |
| | CSV and JSON, fixed file names, into the Output folder | One format only; a time-stamped folder like the assessment |
| | A command in the module | A separate script beside the run scripts; part of a future migration module |
| | Current revisions only; retired and superseded applications included and flagged | Deployed applications only |
| | Requirements, dependencies, supersedence chains and icons are not read | Read them too (more reads per application) |

## Conventions still open to question

| Convention | Value | Where |
|---|---|---|
| Inactive-client limit | 10% | `Test-SctInactiveClient -MaxInactivePercent` |
| Full Administrator limit | 5 | `Test-SctAdministrator -MaxFullAdministrators` |
| Support warning window | 90 days | `Test-SctSiteVersion -WarnDays` |
| Priority rule | See above | `$script:SctCheckTable` |
| Site server disk limits | Warning below 20% free, Fail below 10% (maintainer, 2026-12-04) | `Test-SctSiteServerDisk -WarnPercent -FailPercent` |
| Incremental collections | Warning above 125, Fail above 200 (maintainer, 2026-12-04) | `Test-SctIncrementalCollection -MaxIncremental -FailIncremental` |
| Status words | Pass, Warning, Fail, Info, Investigate, Skipped (maintainer, 2026-12-05) | `New-SctResult` |
| One module file | `SccmToolkit.psm1` holds everything | May need splitting into one file per check as it grows |
