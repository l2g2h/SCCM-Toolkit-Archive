# Maintaining and extending

## How the repository is laid out

| Path | What it is |
|---|---|
| `src/SccmToolkit/SccmToolkit.psm1` | The whole module: tables, checks, runner, output. Commented from top to bottom; start with the header |
| `src/SccmToolkit/SccmToolkit.psd1` | The module manifest: version, the list of exported commands |
| `Invoke-SccmAssessment.ps1` | The one-command run script: requirements, run, results into `.\Output\<time stamp>\`. Uses only the module's public commands |
| `maester-pack/configmgr-migration/` | The Maester pack for the Microsoft 365 half. Has its own README with the layout and how to add a test |
| `Invoke-CmMigrationPack.ps1` | The one-command run script for the pack |
| `tools/Export-SctSiteSnapshot.ps1` | For maintainers: a read-only snapshot of how a live site stores its settings (class names, property lists, site control data, row counts). Secrets are hidden. Use it in a lab to learn the names a new check needs. Its output never goes into GitHub |
| `tests/SccmToolkit.Tests.ps1` | Unit tests (Pester 5). Never contact a site; every read is replaced with made-up Contoso data |
| `checks/Site.Assessment.Tests.ps1` | Optional: runs the assessment against a live site and shows it as Pester tests |
| `.github/workflows/test.yml` | Runs the unit tests on Windows PowerShell 5.1 and PowerShell 7 for every push and pull request |
| `docs/` | This documentation |
| `CHANGELOG.md` | What changed in each version |

## How a check works

```
Invoke-SctAssessment
  -> for each row in $script:SctCheckTable
       -> Test-Sct<Something>            (one check)
            -> Get-SctCimData            (the ONLY function that reads the site; SELECT queries)
            -> decide a status
            -> New-SctResult             (the standard row; looks up Priority and DataSource by Id)
```

Two design points carry everything else:

1. **One read point.** Because every check reads through `Get-SctCimData`, the module is provably read-only, and a unit test can replace that one function to feed a check any data it likes.
2. **One table.** `$script:SctCheckTable` is the single list of checks. The runner, `Get-SctCheck` and the result row all use it.

## Add a check, step by step

1. **Decide what it answers**, and find the Microsoft Learn page that says why it matters. If no Microsoft page documents the class or setting you read, the check is `Undocumented`.
2. **Pick the Id**: `SCT.<AREA>.<nnn>`. Use the next free number in the area. Never reuse or renumber an Id; saved runs are compared by Id.
3. **Write the function** in `SccmToolkit.psm1`, next to similar checks. Template:

```powershell
function Test-SctExample {
    <#
    .SYNOPSIS
    One sentence: what it reports.
    .DESCRIPTION
    Check SCT.AREA.00n.
    READS: the class and properties.
    DECIDES: which status in which case.
    WHY: why the answer matters for a migration.
    .PARAMETER SiteCode
    Three-character site code.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server.
    .EXAMPLE
    Test-SctExample -SiteCode CON
    .NOTES
    NOT VERIFIED: say what has not been compared with a live site.
    .LINK
    https://learn.microsoft.com/...
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.AREA.00n'; $name = 'Good state, as a short phrase'; $area = 'Area'
    $source = 'https://learn.microsoft.com/...'
    # @( ) so that zero rows or one row still has a Count (needed in Windows PowerShell 5.1).
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT Property1, Property2 FROM SMS_SomeClass')
    $data = [pscustomobject]@{ Total = $rows.Count }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'Nothing found.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($rows.Count) found. Say why it matters."
}
```

4. **Add one row to `$script:SctCheckTable`** (Id, Command, Priority, DataSource). Position in the table is run order.
5. **Export it**: add the name to `Export-ModuleMember` at the bottom of the `.psm1` **and** to `FunctionsToExport` in the `.psd1`. Forgetting one of the two is the most common mistake; a unit test will fail with "command not found".
6. **Write unit tests** in `tests/SccmToolkit.Tests.ps1`: at least one per status the check can return, including "nothing returned". Pattern:

```powershell
Describe 'Test-SctExample' {
    It 'warns when rows exist' {
        Mock -ModuleName SccmToolkit Get-SctCimData { [pscustomobject]@{ Property1 = 'a'; Property2 = 1 } }
        (Test-SctExample -SiteCode CON).Status | Should -Be 'Warning'
    }
}
```

   `-ModuleName SccmToolkit` matters: the mock has to replace the function inside the module. A mock body runs inside the module too, so it cannot see variables from the test; pass data through a `$global:` variable if you must (the workload tests do).
7. **Update the documents**: the check's entry in `docs/03-checks.md`, the table in `README.md`, a line in `CHANGELOG.md`, and `docs/07-status-and-roadmap.md` if it is unverified.
8. **Raise the version** in the `.psd1` (see Versions below), open a pull request, and wait for both test jobs to pass.

## A check that needs more than the SMS Provider

Most checks need only a Configuration Manager role. A check that reads something else (so far: Windows on the site server, namespace `root\cimv2`) must not break the run for someone without that access:

1. Read through `Get-SctCimData -Namespace 'root\cimv2'` inside `try`, and in `catch` return `New-SctResult -Status Investigate` with a summary that starts "Could not run:" and that starts "Skipped:" and carries the error text. That keeps the check safe when it is called by itself.
2. Add the check to `$script:SctRequiresTable` with the kind of access, its name and its area. `Invoke-SctAssessment` then tests that access once, warns, and returns the Skipped row without calling the check.
3. A new kind of access (for example SQL Server) needs a new property on the object `Test-SctAccess` returns, tested with one harmless read, and a line in the warning.
4. Unit test both paths: the read works, and the read throws.

## Rules for the code, with the reason for each

| Rule | Reason |
|---|---|
| Checks only read, and only through `Get-SctCimData` | "Safe to run on a production site" must stay true without reading every line |
| No ternary `? :`, `??`, `?.`, `&&`, `||`, `ForEach-Object -Parallel` | They do not exist in Windows PowerShell 5.1, which is what site servers have |
| No `Get-WmiObject` | Removed in PowerShell 7. Use CIM |
| Plain ASCII in `.ps1`/`.psm1` files | 5.1 reads a file without a byte order mark as ANSI, so a typographic dash or quote becomes a parse error |
| `@( ... )` around anything you call `.Count` on | Strict mode is on; in 5.1 a single object has no `Count` |
| Do not use `[ordered]@{}` with integer keys as a lookup | It is indexed by position, not by key. This caused a real bug in the workload decoder |
| Return counts and names in `Data`, never secrets | Results get saved and shared. The PXE check reads only whether a password is set |
| Wording: say what was found, then why it matters, in plain sentences | The summary is read by people who do not know the product's internals |
| Examples and test data use Contoso and Fabrikam | Nothing that identifies a real organization, person or tenant may enter the repository |

## The snapshot tool on a production site

`tools/Export-SctSiteSnapshot.ps1` is a maintainer's tool, not part of an assessment. In a lab, run it as it is. On a large or production site use `-SkipRowCounts`: without it, file 08 reads every row of about fifty classes to count them. The other nine files read settings and class definitions only. Whatever it writes names servers, accounts and the site code, so it stays out of GitHub like every other result.

## The combined report

`Export-SctCombinedReport` reads two saved runs and never a live system. Which site checks stand beside which pack tests is `$script:SctPairTable` near the top of the module: one row per topic, with a list of site check Ids and a list of pack test Ids. To add a topic, add a row there, add it to the list in [02-using.md](02-using.md#the-site-beside-intune-the-combined-page), and extend the unit test "has a row in the pair table". The page deliberately does not translate status words between the two halves and does not score; changing that is a decision for the maintainer, not a code tidy-up.

## Tests

Locally, on a machine with Pester 5:

```powershell
Install-Module Pester -MinimumVersion 5.5.0 -Scope CurrentUser -Force -SkipPublisherCheck
Invoke-Pester -Path .\tests -Output Detailed
```

On GitHub: every push and pull request runs the same tests twice, once under Windows PowerShell 5.1 and once under PowerShell 7 (`.github/workflows/test.yml`, about three minutes). A pull request should not be merged with a red job.

Two things in the workflow look odd and are deliberate:

- **It clones with `git clone` instead of `actions/checkout`.** This repository was created with SHA-256 object names, and the checkout action could not fetch it ("couldn't find remote ref"). If the repository is ever recreated with the default format, the standard action can be used again.
- **There are two separate jobs instead of one job with a matrix.** A step's `shell:` cannot use the `matrix` value, and the shell is exactly what differs (`powershell` = 5.1, `pwsh` = 7).

What the unit tests prove: the logic of each check, for the data shapes the tests invent. What they cannot prove: that a real site returns data in that shape. Only a run against a live site does that.

## Testing the pack

The GitHub test workflow validates the pack on every push (job "Validate the Maester pack": it installs the Graph module, clones Maester and runs `Test-MtPack`). It does not run the tests, because that needs a tenant. To check by hand:

```powershell
Import-Module <path to Maester>\powershell\Maester.psd1
Test-MtPack .\maester-pack\configmgr-migration      # must say IsValid True
```

A run needs a tenant, or an offline stand-in: a small module named `Microsoft.Graph.Authentication` (same GUID as the real one, version 2.27.0) whose `Invoke-MgGraphRequest` answers from JSON files. Maester then loads and runs the pack with no network. Each answer must carry an `@odata.context` property. The stand-in is a test aid and is never committed.

## Versions

`ModuleVersion` in the `.psd1`, `major.minor.patch`:

- **minor** goes up when checks or commands are added (0.1.0 to 0.7.0 were one pull request each).
- **patch** goes up for fixes, comments and documentation shipped with the module.
- **1.0.0** is reserved for when the checks have been verified against a live site.

Every version gets an entry in `CHANGELOG.md`.

## Keep the support table current

`$script:SctSupportTable` at the top of the `.psm1` is a hand copy of Microsoft's version list. When Microsoft releases a Configuration Manager version:

1. Open https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions
2. Add a row at the top: build number, version name, support end date.
3. Update the "Read" date in the comment above the table.
4. Add a unit test only if the logic changed; the existing tests use fixed dates and keep passing.

A site newer than the table is reported as `Info` ("update the table"), never as a failure, so a stale table is visible without being alarming.

## After the first live run

The first run against a real site will correct several checks. For each check marked `Undocumented` or NOT VERIFIED:

1. Compare the result with the console (the table in [02-using.md](02-using.md#checking-the-answers-against-the-console)).
2. If it matches, add the check to `$script:SctVerifiedTable` near the top of the module with the site's version (`'SCT.SITE.001' = '2509'`), remove the NOT VERIFIED note from its help and its line in [07-status-and-roadmap.md](07-status-and-roadmap.md), and adjust the "Verified marker" unit test that expects zero verified checks. `DataSource` stays `Undocumented` if Microsoft still does not document the class: that word is about documentation, not about verification.
3. If it does not match, list the real names read-only (for example `Get-CimInstance -Namespace root\sms\site_CON -Query "SELECT * FROM SMS_SCI_Component WHERE ComponentName LIKE '%DISCOVERY%'" | Select-Object -ExpandProperty Props`), correct the check, and add a unit test with the real shape (names replaced by Contoso).

Paste lab output into a private place, never into GitHub.

## Before every push: the privacy check

Search what you are about to push for anything real:

```powershell
git diff origin/main --stat
git diff origin/main | Select-String -Pattern '\.local|\.corp|\.internal|@[a-z0-9-]+\.(com|net|org)|S-1-5-21|[0-9]{1,3}(\.[0-9]{1,3}){3}'
```

Anything other than `contoso`, `fabrikam`, `learn.microsoft.com`, `github.com` and `noreply` addresses needs a look. This applies equally to commit messages, branch names and pull request text.

## Pull requests

- One change per pull request. Branch from `main`.
- If a second change builds on an unmerged first one, branch from the first and say so in the pull request; merge them in order.
- The maintainer merges. Nobody else, and no automation.
- The pull request text says what was added, what was verified and how, and what was **not** verified.

## Known traps (each cost time once)

| Trap | What to do |
|---|---|
| Pester mock body cannot see test variables | Use a `$global:` variable, set in the test and removed after |
| A script block or helper that returns `@(...)` hands back one row as a bare object | Wrap the call, not only the body: `$rows = @(& $read 'SMS_X')`. Under strict mode a bare object has no `Count` |
| `Measure-Object -Sum` on an empty list returns nothing in Windows PowerShell 5.1 | `.Sum` then fails under strict mode. Add the numbers up in a `foreach` loop |
| The SMS Provider answers "Generic failure" when a query names properties of `SMS_BootImagePackage` | Use `SELECT *` for that class (and, until proven otherwise, for the other image and driver package classes) |
| Network Discovery is not switched by `SETTINGS` like the Active Directory methods | It has its own property, `Discovery Enabled` (`TRUE`/`FALSE`). Heartbeat Discovery is in `SMS_SCI_ClientConfig`, item `Client Properties` |
| A value that "everyone knows" turns out backwards (`ENABLEKERBEROSCHECK`: 3 = NTLM fallback allowed, 2 = not) | Compare with the console before trusting it, and read how at least two other tools interpret it |
| A secret hidden by column name still leaks from name-and-value rows (`SMS_SCI_SCProperty`) | Test the setting's name (`PropertyName`) as well as the column name. The snapshot tool does this since 0.12.0 |
| A property such as `SDMPackageXML` comes back empty from a query | It is a lazy property. Fetch the single object again (`$obj | Get-CimInstance`). `Get-SctPolicyXml` does this |
| `SMS_ComponentSummarizer` returns nothing | The class needs a `TallyInterval` in the `WHERE` clause |
| `$name:` inside a double-quoted string | PowerShell reads it as a drive-qualified variable. Write `${name}:` |
| A function works when called directly but "is not recognized" from outside | It is missing from `Export-ModuleMember` or from `FunctionsToExport` |
