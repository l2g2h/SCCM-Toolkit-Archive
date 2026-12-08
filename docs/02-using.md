# Using the toolkit

## What you need

| Need | Detail |
|---|---|
| PowerShell | Windows PowerShell 5.1 (on every Windows Server) or PowerShell 7. Nothing else has to be installed to run the checks. |
| Where to run | On the site server, or on any Windows machine that can reach the server hosting the SMS Provider. |
| Network, if remote | WinRM to the SMS Provider server (CIM uses WS-Management by default). Running on the server itself needs no WinRM. |
| Access | A Configuration Manager administrative user that can read the site. The intent is that the built-in **Read-only Analyst** role is enough. This is **not yet confirmed**; if a check returns `Investigate` with an access message, note which one and try a broader role. |
| Pester 5 | Only if you want the run shown as Pester tests. Optional. |

Two checks (`SCT.SRV.001`, `SCT.SRV.002`) also read Windows on the site server (disks, local Administrators group). Run on the server itself, any account can; from another machine that needs local administrator rights on the server. Without it the run **warns at the start, names the checks it will skip, carries on**, and those checks come back as `Skipped` with the reason. `Get-SctCheck` shows what each check requires.

The module makes no changes. It sends `SELECT` queries only.

## Get it

Download or clone https://github.com/l2g2h/SCCM-Toolkit and copy the folder to the machine you will run from. It is not yet published to the PowerShell Gallery.

If Windows blocks the files because they were downloaded: `Get-ChildItem -Recurse | Unblock-File`. If scripts are not allowed to run in this session: `Set-ExecutionPolicy -Scope Process RemoteSigned`.

## Run it: the one command

On the site server, in the folder you copied:

```powershell
.\Invoke-SccmAssessment.ps1
```

From another machine, or with another account:

```powershell
.\Invoke-SccmAssessment.ps1 -SiteServer cm01.contoso.com -Credential (Get-Credential) -Title 'Contoso assessment'
```

The script shows five numbered steps as it works (requirements, run details, connect, one line per check, write results) and then says where the files are. It creates `.\Output\<yyyyMMdd-HHmmss>\` in the folder you ran it from, with:

| File | For |
|---|---|
| `assessment.html` | The report to read or send |
| `summary.md` | Counts, what needs attention, run details |
| `results.json` | Keeping the run and comparing it with a later one |
| `results.csv` | The same rows in Excel |

It installs nothing and changes nothing on the site. `-Quiet` shows only the final summary; `-PassThru` also returns the rows. `Get-Help .\Invoke-SccmAssessment.ps1 -Full` has the rest. The `Output` folder is in `.gitignore`, so results cannot be committed here by accident.

## Run it: by hand

The script above only strings together the module's commands. To use them yourself, on the site server:

```powershell
cd <folder you copied>
Import-Module .\src\SccmToolkit\SccmToolkit.psd1
Invoke-SctAssessment | Format-Table Id, Priority, Status, Summary -AutoSize
```

From another machine:

```powershell
Invoke-SctAssessment -SiteServer cm01.contoso.com | Format-Table Id, Priority, Status, Summary -AutoSize
```

With another account:

```powershell
$session = New-CimSession -ComputerName cm01.contoso.com -Credential (Get-Credential)
Invoke-SctAssessment -CimSession $session -SiteServer cm01.contoso.com
```

The site code is found automatically. Give `-SiteCode CON` to skip the lookup or to pick one site on a server that serves several.

Useful views:

```powershell
$results = Invoke-SctAssessment

# Only what needs attention
$results | Where-Object Status -in Fail, Warning, Investigate | Format-List Id, Name, Status, Summary

# Everything, with the numbers behind each finding
$results | Format-List Id, Priority, Status, Summary, Data

# One check by itself
Test-SctClientPush -SiteCode CON | Format-List *
```

## Keep it, report it, compare it

```powershell
$results | Export-SctResult -Path .\run-2026-12-04.json          # keep the run
$results | Export-SctHtmlReport -Path .\assessment.html -Title 'Contoso assessment'   # one page to read or send

# Later: what changed since the first run?
$before = Import-SctResult .\run-2026-12-04.json
$after  = Invoke-SctAssessment
Compare-SctResult -Reference $before -Difference $after | Where-Object Change -ne Unchanged
```

`Compare-SctResult` compares the **status** of each check. A count that moved while the status stayed the same shows as `Unchanged`; look at `Data` in the two files for the numbers.

## The site beside Intune: the combined page

When you have run both halves (the site assessment and the Microsoft 365 pack), one command puts them on one HTML page. It only reads the two `results.json` files; it contacts nothing, so the runs can be from different days, machines and accounts.

```powershell
Import-Module .\src\SccmToolkit\SccmToolkit.psd1
Export-SctCombinedReport `
    -SiteResultPath .\Output\<site run folder>\results.json `
    -PackResultPath .\Output\<pack run folder>\results.json `
    -Path .\Output\combined.html -Title 'Contoso: site and Intune'
```

What is on the page:

1. **Side by side**: seven migration topics that both halves look at (co-management workloads, devices enrolled in Intune, device join state, inactive and stale devices, applications and packages, software updates, operating system deployment). The site's finding is on the left, Intune's on the right. If one side's check is not in its run, the cell says "not in this run".
2. **Every site check**, findings that need attention first.
3. **Every pack test**, Failed and Investigate first.

Each half keeps its own status words (the site: Pass, Warning, Fail, Info, Investigate, Skipped; the pack: Passed, Failed, Investigate, Skipped). The page does not translate one into the other and gives no overall score: that judgement stays with the person reading it.

The page holds server names, the site code and device counts of a tenant. Keep it out of public places and out of GitHub.

## One folder of reports from a run

Draft; **not yet run on the files of a real run**.

```powershell
.\Export-SccmReportSet.ps1 -ResultPath .\Output\<time stamp>\results.json -PreparedFor 'Contoso' -PreparedBy 'Your name'
```

Writes a folder `report` next to the results file and prints the path of `index.html` to open. The summary page
shows the counts and what needs attention, and links to: `findings.html` (every site check), `site-documentation.html`
(what is there), `Assessment.docx` (the Word document; `-NoWord` leaves it out), and, when you give it the data,
`combined.html` (`-PackResultPath <the Intune pack's results.json>`) and `devices.html`
(`-DeviceResultPath <folder or share of device results>`). `-Path` puts the folder somewhere else. Nothing is read
from the site, the tenant or a device: only result files. The folder holds names from the runs: keep it out of
public places.

## Site documentation: what is there

Draft, added in 0.14.0; **not yet run on the rows of a real site**.

```powershell
$rows = Import-SctResult -Path .\Output\<time stamp>\results.json
Export-SctSiteDocumentation -Result $rows -Path .\Output\<time stamp>\doc
```

Writes `site-documentation.json` and `site-documentation.html`. The assessment says what needs attention; this
page lays out everything the checks read, by area (site inventory first), with no verdict colours, as a record
of the site before it changes. Rows that could not be read are listed at the end. It reads nothing from the site
itself, so it shows exactly as much as the checks of that run read. The files hold server, account and
collection names: keep them out of public places.

## Draft: a worksheet for comparing a run with the console

Draft, added in 0.14.0 for the maintainer to try; its shape may change.

```powershell
Import-SctResult .\Output\<run folder>\results.json | Export-SctVerificationSheet -Path .\Output\verify.md
```

One Markdown file with a row per check: what the toolkit found, where to look in the console, whether the check is already verified, and an empty "Matches?" column. Checks that are not yet verified come first. Use it on the first run at any site. A "No" is a fault in the toolkit worth reporting; a "Yes" lets a maintainer mark the check verified.

The same console paths are in `Get-SctCheck` (column `Console`) and in the table under "Checking the answers against the console" below.

## Draft: export the applications for repackaging

Draft, added in 0.14.0; **not yet run against a site that has applications**.

```powershell
Export-SctApplicationInventory -Path .\Output
```

Read-only. Writes `applications.csv` and `applications.json` with one row per deployment type: application, version, publisher, deployed / retired / superseded, technology, install and uninstall command lines, content source folder, detection method, install context. An application whose definition cannot be read still gets a row with the reason in `Note`. This is the worklist for building Intune Win32 apps; it packages and uploads nothing.

It reads each application's definition separately, so allow about a second per ten applications. Command lines sometimes carry licence keys or passwords: keep the files out of public places and out of GitHub.

## Run it as Pester tests (optional)

```powershell
$container = New-PesterContainer -Path .\checks\Site.Assessment.Tests.ps1 -Data @{ SiteServer = 'cm01.contoso.com' }
Invoke-Pester -Container $container -Output Detailed
```

Each check becomes one test. `Pass` and `Info` count as passed; `Warning`, `Fail` and `Investigate` count as failed, with the summary as the reason. `Skipped` shows as skipped.

## The result row

Every check returns one object with these properties:

| Property | What it holds |
|---|---|
| `Id` | `SCT.<AREA>.<nnn>`, for example `SCT.CLIENT.001`. Stable: saved runs are compared by it. |
| `Name` | Short name, worded as the good state |
| `Area` | Group heading (Site, Co-management, Client deployment, Security, Site operations, ...) |
| `Priority` | `High`, `Medium` or `Low`. See below |
| `Status` | `Pass`, `Warning`, `Fail`, `Info`, `Investigate` or `Skipped`. See below |
| `Summary` | One or two plain sentences: what was found and why it matters |
| `SiteCode` | The site the row is about |
| `Source` | The Microsoft Learn page behind the check |
| `DataSource` | `Documented` or `Undocumented`: whether Microsoft documents what the check reads |
| `Verified` | `True` once the check has been compared with the console on a live site. `False` for every check today |
| `VerifiedOn` | The Configuration Manager version it was verified on |
| `Data` | The numbers and names behind the summary, as an object |
| `CheckedAt` | When the check ran |

### What the status words mean

| Status | Meaning | What to do |
|---|---|---|
| `Pass` | Looked, found nothing to do | Nothing |
| `Warning` | Needs a decision or cleanup before or during the migration | Read the summary; plan it |
| `Fail` | Broken or out of support right now | Fix before relying on the site |
| `Info` | A count or a fact, with no judgement (how many applications, which discovery methods are on) | Use it for sizing and planning |
| `Skipped` | There is nothing to judge. No site check returns it today. (Until 0.13.0 this word was used for a check the account lacked access for; since 0.14.0 that is `Investigate` with a summary that starts "Could not run:") | Not a finding |
| `Investigate` | The check could not read what it needs or something went wrong in it: the data is missing, or this site's layout differs from what the check expects. (Called `Error` before version 0.11.0) | Not a finding about the site. Note the message; it usually means access, or a check that needs correcting |

### What the priority words mean

| Priority | Meaning |
|---|---|
| `High` | Microsoft documents it as something that blocks or breaks a cutover, or it is a known attack path against Configuration Manager |
| `Medium` | Needs a replacement or cleanup decision |
| `Low` | Context |

Priority is about the check, not the finding: a High check that passes is still listed as High.

### "Documented" and "Verified" are two different things

- `DataSource` answers: does Microsoft document what this check reads?
- `Verified` answers: has someone seen this check give the right answer on a real site?

A check can be documented and still unverified (today, all of them are unverified). The HTML report says at the top how many checks are unverified and has a Verified column.

### "Unconfirmed data source"

Half of the checks read site settings that Microsoft does not document (the site control data, the co-management state). Their class and property names came from general knowledge of the product and from what community tools read. They are marked `DataSource = Undocumented`, and the HTML report shows "(unconfirmed data source)" next to them. Until a check has been compared with the console on a live site, treat its result as a pointer to look, not as a fact. [07-status-and-roadmap.md](07-status-and-roadmap.md) lists exactly what is unconfirmed.

## The files that come out

| File | Made by | Contains | Safe to share publicly? |
|---|---|---|---|
| `*.json` | `Export-SctResult` | Tool name, module version, time, and every result row with its `Data` | **No.** Server names, site code, sometimes account names |
| `*.html` | `Export-SctHtmlReport` | One self-contained page: counts per status, then a table, findings first. No scripts, no external files | **No.** Same reason |

Keep both out of GitHub, issues and pull requests. When reporting a problem with a check, replace names with Contoso-style placeholders first.

## Checking the answers against the console

For the first run on any site, compare each result with what the console shows:

| Check | Where to look in the console |
|---|---|
| SCT.SITE.001 | Administration > Site Configuration > Sites (version, build) |
| SCT.SITE.002 | Administration > Sites > Site Maintenance > Backup Site Server |
| SCT.COMGMT.* | Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads) |
| SCT.CLOUD.001 | Administration > Cloud Services > Cloud Management Gateway |
| SCT.CLIENT.001, .003 | Administration > Sites > Client Installation Settings > Client Push Installation (General and Accounts tabs) |
| SCT.ACCT.001 | Administration > Sites > Configure Site Components > Software Distribution > Network access account |
| SCT.DISC.001 | Administration > Hierarchy Configuration > Discovery Methods |
| SCT.CLIENT.002 | Monitoring > Client Status |
| SCT.SUP.001, SCT.OPS.003 | Administration > Servers and Site System Roles; Monitoring > Software Update Point Synchronization Status |
| SCT.REPL.001, .003 | Software Library > Applications; Operating Systems > Task Sequences |
| SCT.OPS.001, .002 | Monitoring > System Status > Component Status, Site Status |
| SCT.OPS.004 | Administration > Hierarchy Configuration > Boundaries (Group Count column) |
| SCT.SEC.001 | Administration > Distribution Points > properties > PXE tab |
| SCT.SEC.002 | Software Library > Operating Systems > Boot Images > properties > Customization |
| SCT.SEC.003 | Administration > Security > Administrative Users |
| SCT.SEC.004 | Administration > Hierarchy Configuration > Active Directory Forests |
| SCT.CLOUD.004 | Administration > Site Configuration > Sites > Properties > Communication Security |
| SCT.CLIENT.004 | Administration > Site Configuration > Sites > Client Installation Settings > Software Update-Based Client Installation |
| SCT.CLIENT.005 | Administration > Site Configuration > Sites > Properties > Publishing; Client Installation Settings > Client Push Installation > Installation Properties |
| SCT.CLIENT.007 | Assets and Compliance > Devices (Client Version column); Monitoring > Client Status |
| SCT.ACCT.002 | Administration > Hierarchy Configuration > Discovery Methods > each Active Directory method > the account on its search location |
| SCT.SUP.003 | Administration > Site Configuration > Servers and Site System Roles > Software update point > Properties |
| SCT.JOIN.002 | Administration > Client Settings > Default Client Settings > Cloud Services |
| SCT.SITE.003 | Administration > Site Configuration > Sites > Site Maintenance |
| SCT.INV.001 | Administration > Site Configuration > Sites |
| SCT.INV.002, .003, .005 | Administration > Site Configuration > Servers and Site System Roles; Administration > Distribution Points |
| SCT.REPL.004 | Assets and Compliance > Compliance Settings > Configuration Baselines (Deployed column) |
| SCT.REPL.006 | Software Library > Software Updates > Third-Party Software Update Catalogs; the software update point component properties |
| SCT.REPL.007 | Assets and Compliance > Device Collections, User Collections (Maintenance Windows column) |
| SCT.REPL.008, .009 | Administration > Client Settings; Assets and Compliance > Endpoint Protection > Antimalware Policies |
| SCT.REPL.011 | Software Library > Operating Systems > Boot Images, Operating System Images, Operating System Upgrade Packages, Driver Packages |
| SCT.CLOUD.003 | Administration > Cloud Services > Azure Services, Microsoft Entra Tenants |
| SCT.SEC.005 | Administration > Site Configuration > Sites > Properties > Signing and Encryption; Sites > Hierarchy Settings > Client Approval and Conflicting Records |
| SCT.SUP.004 | Administration > Client Settings > Default Client Settings > Software Updates |
| SCT.INV.007 | Administration > Site Configuration > Servers and Site System Roles (Reporting services point); Monitoring > Reporting |

Console paths are from general knowledge of the product and may differ slightly by version.

## When something goes wrong

| What you see | Likely cause |
|---|---|
| `No SMS Provider found on '<server>'` | The server does not host the SMS Provider. Use the server that does (often the site server). |
| Every check is `Investigate` with an access or "Invalid namespace" message | The account has no rights on the site, or the site code is wrong |
| Every check is `Investigate` with a WinRM message | Remote run without WinRM access. Run on the server itself, or enable WinRM |
| One check is `Investigate`: "... was not found in the site control data" | That check expects a name this site does not have. This is exactly the information needed to correct an unconfirmed check; please report it (with names replaced) |
| `Test-SctClientOperatingSystem` is slow | It reads one row per client. Expected on large sites |
| A build "is newer than this module's support table" | The support table needs a new row. See [04-maintaining.md](04-maintaining.md#keep-the-support-table-current) |
