<#
.SYNOPSIS
Runs the Microsoft 365 half of the assessment (the Maester pack in maester-pack\configmgr-migration) with one
command and writes the results into an Output folder.

.DESCRIPTION
WHAT IT DOES, in five numbered steps shown on screen:
  1. Checks the requirements and installs what is missing for the current user (unless -SkipInstall):
     the module Microsoft.Graph.Authentication.
  2. Finds and loads Maester, version 3.0 or later.
  3. Signs in to Microsoft Graph through Maester (unless -SkipConnect).
  4. Runs every test of the pack.
  5. Writes results.json, results.csv and summary.md to <OutputPath>\<yyyyMMdd-HHmmss>\. Each row holds
     Id, Title, Result, Severity, Detail, Recommendation (what to do, from the test's own page) and Links.

WHAT IT CHANGES: nothing in the tenant. The pack only reads. Graph permissions, all read-only:
DeviceManagementManagedDevices.Read.All, Device.Read.All (or Directory.Read.All),
DeviceManagementServiceConfig.Read.All, DeviceManagementConfiguration.Read.All, DeviceManagementApps.Read.All
DeviceManagementScripts.Read.All, Organization.Read.All, User.Read.All and, for one test, Policy.Read.All. A missing permission is reported at sign-in; the other tests still run. On this computer it may
install one module for the current user and it creates the Output folder.

WHERE MAESTER COMES FROM, in this order: -MaesterPath; a Maester module already loaded in this session; a
folder named maester or maester-secure-score next to this repository; the installed Maester module.

The result files name devices of the tenant. Keep them out of public places. The Output folder is in
.gitignore so it cannot be committed here by accident.

This is the companion of Invoke-SccmAssessment.ps1, which runs the on-premises half against the site.

.PARAMETER OutputPath
Folder under which a time-stamped run folder is created. Default: .\Output in the folder you run from.

.PARAMETER MaesterPath
Path to Maester.psd1, or to a clone of Maester (its powershell\Maester.psd1 is used).

.PARAMETER TenantId
Tenant to sign in to. Leave out to use the account's home tenant.

.PARAMETER UseDeviceCode
Sign in with a device code instead of a browser window.

.PARAMETER SkipConnect
Do not sign in; use the Graph session that is already open.

.PARAMETER SkipInstall
Do not install missing modules; stop and say what is missing instead.

.PARAMETER Quiet
Show only the numbered steps and the final summary, not the detailed progress of Maester and the sign-in.

.PARAMETER SiteResultsPath
The results.json of a site assessment (written by Invoke-SccmAssessment.ps1). With it, the pack's 56 imported
site tests (MP.CMMIG.9xxx) show that assessment's results. Without it they look for results.json in the current
folder and otherwise end as Investigate ("could not run").

.PARAMETER SiteOnly
Run only the imported site tests. No sign-in and no tenant are needed: the tests read the results file.

.PARAMETER IntuneOnly
Run only the Intune and Microsoft Entra tests and leave the 56 imported site tests out of the run and of the
results. For a tenant with no Configuration Manager site, or when no site assessment is at hand.
Cannot be given together with -SiteOnly or -SiteResultsPath.

.PARAMETER MaesterReport
OFF unless you give it. Also writes Maester's own report (HTML, JSON, markdown) into a subfolder "maester"
of the run folder. Maester only makes that report for an INSTALLED pack, so with this switch the script
first installs the pack from this repository's folder into the folder you run from (Install-MtPack with
-Scope Project), then runs it with Invoke-Maester -Pack CMMIG -SkipBuiltIn. The tests run once; this
script's own result files are written from the same run.
What that leaves behind: maester-config.json and maester-packs.lock.json in the folder you run from (both
name the path of this repository on your computer), and a copy of the pack in Maester's pack store under
your user profile (.maester\packs). Nothing is sent anywhere: a local folder is not reported by
Install-MtPack, Invoke-Maester is called with -DisableTelemetry, and MAESTER_DISABLE_TELEMETRY is set to 1
for the length of the run. Without this switch none of this happens.
TRIED ONLY WITH MADE-UP DATA on PowerShell 7 under Linux; not yet on Windows or against a tenant.

.EXAMPLE
.\Invoke-CmMigrationPack.ps1

.EXAMPLE
.\Invoke-CmMigrationPack.ps1 -SiteOnly -SiteResultsPath .\Output\20261208-090000\results.json

Shows a site assessment as Maester results (results.json, results.csv, summary.md). No sign-in.
Add -MaesterReport to get Maester's own HTML report as well.

.EXAMPLE
.\Invoke-CmMigrationPack.ps1 -MaesterReport

Runs the pack through Maester itself, so the run folder also holds Maester's HTML report (folder "maester").
See the parameter for what that leaves in the folder you run from.

.EXAMPLE
.\Invoke-CmMigrationPack.ps1 -IntuneOnly

Runs the 31 Intune and Microsoft Entra tests and nothing else.

.EXAMPLE
.\Invoke-CmMigrationPack.ps1 -SiteResultsPath .\Output\20261208-090000\results.json

Runs the Intune and Microsoft Entra tests and the imported site tests together.

.EXAMPLE
.\Invoke-CmMigrationPack.ps1 -MaesterPath ..\maester -Quiet

.NOTES
Works in Windows PowerShell 5.1 and PowerShell 7. MIT License. Documentation: docs\08-microsoft-365-pack-plan.md
and maester-pack\configmgr-migration\README.md. NOT YET RUN AGAINST A TENANT.
#>
[CmdletBinding()]
param(
    [string] $OutputPath = (Join-Path (Get-Location) 'Output'),
    [string] $MaesterPath,
    [string] $TenantId,
    [switch] $UseDeviceCode,
    [switch] $SkipConnect,
    [switch] $SkipInstall,
    [switch] $Quiet,
    [string] $SiteResultsPath,
    [switch] $SiteOnly,
    [switch] $IntuneOnly,
    [switch] $MaesterReport
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
if ($IntuneOnly -and ($SiteOnly -or $SiteResultsPath)) { throw '-IntuneOnly leaves the site tests out; it cannot be combined with -SiteOnly or -SiteResultsPath.' }
$started = Get-Date
$detail = -not $Quiet          # passed as -Verbose: to the commands whose progress is worth seeing
function Write-Step { param([string] $Text) Write-Host $Text }
function Get-Elapsed { '{0:N0}s' -f ((Get-Date) - $started).TotalSeconds }

$packPath = Join-Path $PSScriptRoot 'maester-pack\configmgr-migration'
if (-not (Test-Path -LiteralPath (Join-Path $packPath 'maester-pack.json'))) {
    throw "The pack was not found at $packPath. Keep this script in the repository folder."
}

# ---- Step 1: requirements ------------------------------------------------------------------------------
Write-Step 'Step 1 of 5: checking requirements'
$needed = @{ 'Microsoft.Graph.Authentication' = '2.27.0' }   # the version Maester 3.0 asks for
$missing = @()
foreach ($name in $needed.Keys) {
    $have = Get-Module -Name $name -ListAvailable | Sort-Object Version -Descending | Select-Object -First 1
    if ($have -and $have.Version -ge [version]$needed[$name]) {
        Write-Step "         $name $($have.Version) is installed."
        continue
    }
    if ($SkipInstall) { $missing += $name; continue }
    Write-Step "         Installing $name for the current user (this can take a few minutes)..."
    Install-Module -Name $name -MinimumVersion $needed[$name] -Scope CurrentUser -Force -AllowClobber -Verbose:$detail
}
if ($missing.Count -gt 0) {
    $commands = ($missing | ForEach-Object { "Install-Module $_ -Scope CurrentUser" }) -join '; '
    throw "Missing: $($missing -join ', '). Install with: $commands   (or run without -SkipInstall)."
}

# ---- Step 2: find and load Maester -----------------------------------------------------------------------
Write-Step "Step 2 of 5: loading Maester (from source files this can take a minute or more) ($(Get-Elapsed))"
$manifest = $null
if ($MaesterPath) {
    if (Test-Path -LiteralPath $MaesterPath -PathType Container) { $manifest = Join-Path $MaesterPath 'powershell/Maester.psd1' } else { $manifest = $MaesterPath }
    if (-not (Test-Path -LiteralPath $manifest)) { throw "Maester was not found at '$manifest'." }
}
elseif (-not (Get-Module -Name Maester)) {
    # A clone next to this repository, under either of the two names the maintainer uses.
    $root = Split-Path -Parent $PSScriptRoot
    foreach ($name in @('maester', 'maester-secure-score')) {
        $candidate = Join-Path $root "$name/powershell/Maester.psd1"
        if (Test-Path -LiteralPath $candidate) { $manifest = $candidate; break }
    }
}
if ($manifest) { Import-Module $manifest -Force -Verbose:$detail }
elseif (-not (Get-Module -Name Maester)) { Import-Module Maester -Verbose:$detail }
$maester = Get-Module -Name Maester | Select-Object -First 1
if (-not $maester) { throw 'Maester could not be loaded. Put a copy next to this repository (git clone https://github.com/maester365/maester) or pass -MaesterPath.' }
if ($maester.Version -lt [version]'3.0') { throw "This pack needs Maester 3.0 or later; version $($maester.Version) was loaded from $($maester.ModuleBase). Pass -MaesterPath with the path to a newer copy." }
Write-Step "         Maester $($maester.Version) from $($maester.ModuleBase)"

# ---- Step 3: sign in -------------------------------------------------------------------------------------
if ($SiteOnly) {
    Write-Step "Step 3 of 5: no sign-in (-SiteOnly): only the imported site assessment tests run, and they read a file ($(Get-Elapsed))"
}
elseif ($SkipConnect) {
    Write-Step "Step 3 of 5: sign-in skipped (-SkipConnect); using the open Graph session ($(Get-Elapsed))"
}
else {
    Write-Step "Step 3 of 5: signing in to Microsoft Graph; a browser window or a device code follows ($(Get-Elapsed))"
    $connect = @{ Service = 'Graph'; IncludePreview = $true }
    if ($TenantId) { $connect['TenantId'] = $TenantId }
    if ($UseDeviceCode) { $connect['UseDeviceCode'] = $true }
    Connect-Maester @connect -Verbose:$detail
}
# Say up front if the session lacks a permission the pack reads with. The tests still run; the ones that
# cannot read are reported by Maester as skipped or failed with the reason.
$context = $null
if (-not $SiteOnly) { $context = Get-MgContext }
$scopes = @()
if ($context -and $context.Scopes) { $scopes = @($context.Scopes) }
# Each entry: the permission, what else would do instead, and which tests read with it.
$wanted = @(
    @{ Scope = 'DeviceManagementManagedDevices.Read.All'; Or = @('DeviceManagementManagedDevices.ReadWrite.All'); Tests = 'co-management tests (2xxx)' }
    @{ Scope = 'Device.Read.All'; Or = @('Directory.Read.All'); Tests = 'join state tests (3xxx)' }
    @{ Scope = 'DeviceManagementServiceConfig.Read.All'; Or = @('DeviceManagementServiceConfig.ReadWrite.All'); Tests = 'enrollment tests (1003 to 1005) and the Autopilot test (4010)' }
    @{ Scope = 'DeviceManagementConfiguration.Read.All'; Or = @('DeviceManagementConfiguration.ReadWrite.All'); Tests = 'compliance, configuration and update ring tests (4002 to 4004)' }
    @{ Scope = 'DeviceManagementApps.Read.All'; Or = @('DeviceManagementApps.ReadWrite.All'); Tests = 'the Win32 app test (4006)' }
    @{ Scope = 'DeviceManagementScripts.Read.All'; Or = @('DeviceManagementScripts.ReadWrite.All'); Tests = 'the scripts and Remediations count (4013)' }
    @{ Scope = 'Organization.Read.All'; Or = @('Directory.Read.All'); Tests = 'the synchronised users count (3004)' }
    @{ Scope = 'User.Read.All'; Or = @('Directory.Read.All'); Tests = 'the synchronised users count (3004)' }
    @{ Scope = 'Policy.Read.All'; Or = @(); Tests = 'the automatic enrollment test (1002), which then ends as Investigate with the manual steps' }
)
if ($SiteOnly) { $wanted = @() }
foreach ($item in $wanted) {
    $held = @(@($item.Scope) + @($item.Or) | Where-Object { $scopes -contains $_ })
    if ($held.Count -eq 0) {
        Write-Warning "The Graph session does not hold $($item.Scope). Affected: $($item.Tests). Those end as Investigate; the other tests continue."
    }
}

# ---- Step 4: run the pack --------------------------------------------------------------------------------
Write-Step "Step 4 of 5: running the pack's tests ($(Get-Elapsed))"
# The imported site assessment tests (9xxx) read a results.json from Invoke-SccmAssessment.ps1. -SiteResultsPath
# tells them where it is, through the pack's setting ConfigMgrSite.ResultsPath. Maester takes settings from
# -Config; once -Config is given it no longer looks for a maester-config.json by itself, so a local one is
# passed along first when it exists.
$config = $null
if ($SiteResultsPath) {
    $siteFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($SiteResultsPath)
    if (-not (Test-Path -LiteralPath $siteFile -PathType Leaf)) { throw "Site results file not found: $siteFile" }
    $config = @()
    $localConfig = Join-Path (Get-Location).Path 'maester-config.json'
    if (Test-Path -LiteralPath $localConfig) { $config += $localConfig }
    $config += [pscustomobject]@{ GlobalSettings = [pscustomobject]@{ 'ConfigMgrSite.ResultsPath' = $siteFile } }
}
elseif (-not $IntuneOnly -and -not (Test-Path -LiteralPath (Join-Path (Get-Location).Path 'results.json'))) {
    Write-Step '         No -SiteResultsPath and no results.json in this folder: the 56 imported site tests (9xxx) will end as Investigate ("could not run"). Give -SiteResultsPath to include a site assessment, or -IntuneOnly to leave those tests out.'
}
$siteIds = @(Get-ChildItem -LiteralPath (Join-Path $packPath 'tests') -Filter 'Test.MP.CMMIG.9*.ps1' | ForEach-Object { $_.BaseName -replace '^Test\.', '' })
$run = @{ Path = $packPath }
if ($null -ne $config) { $run['Config'] = $config }
if ($SiteOnly) { $run['Id'] = $siteIds }
if ($IntuneOnly) {
    $run['Id'] = @(Get-ChildItem -LiteralPath (Join-Path $packPath 'tests') -Filter 'Test.MP.CMMIG.*.ps1' | ForEach-Object { $_.BaseName -replace '^Test\.', '' } | Where-Object { $siteIds -notcontains $_ })
}
$folder = Join-Path $OutputPath $started.ToString('yyyyMMdd-HHmmss')
$maesterFolder = $null
if ($MaesterReport) {
    # Maester writes its own report only for an installed pack (run on a bare folder, the pack's helper
    # functions are not loaded and every test ends as Error). So: install from this folder into the folder
    # the script is run from, then run through Invoke-Maester. No telemetry at any point.
    $oldTelemetry = $env:MAESTER_DISABLE_TELEMETRY
    $env:MAESTER_DISABLE_TELEMETRY = '1'
    try {
        Write-Step '         -MaesterReport: installing the pack from this repository into the current folder (writes maester-config.json and maester-packs.lock.json here; nothing is sent anywhere)'
        Install-MtPack $packPath -Scope Project -Force -NonInteractive -AcceptRisk Low | Out-Null
        $maesterFolder = Join-Path $folder 'maester'
        [void](New-Item -ItemType Directory -Path $maesterFolder -Force)
        $maesterRun = @{
            Pack = 'CMMIG'; SkipBuiltIn = $true; DisableTelemetry = $true; SkipGraphConnect = $true
            SkipVersionCheck = $true; NonInteractive = $true; NoLogo = $true; PassThru = $true
            OutputFolder = $maesterFolder
        }
        if ($null -ne $config) {
            # The install has just written the pack into the local maester-config.json; pass it along with
            # the setting, because -Config stops Maester looking for the file by itself.
            $maesterRun['Config'] = @((Join-Path (Get-Location).Path 'maester-config.json'), $config[-1])
        }
        if ($run.ContainsKey('Id')) { $maesterRun['TestId'] = $run['Id'] }
        if ($Quiet) { $maesterRun['Verbosity'] = 'None' }
        $maesterResult = Invoke-Maester @maesterRun
        # With -SiteOnly or -IntuneOnly Maester lists the tests left out as NotRun; they stay out of this script's files.
        $rows = @($maesterResult.Tests | Where-Object { "$($_.Result)" -ne 'NotRun' })
    }
    finally { $env:MAESTER_DISABLE_TELEMETRY = $oldTelemetry }
}
else {
    $rows = @(Invoke-MtTest @run -Verbose:$detail)
}
foreach ($row in $rows) { Write-Host ('         {0,-12} {1,-15} {2}' -f $row.Result, $row.Id, $row.Title) }

# ---- Step 5: write the results ---------------------------------------------------------------------------
Write-Step "Step 5 of 5: writing results ($(Get-Elapsed))"
[void](New-Item -ItemType Directory -Path $folder -Force)
# "What to do" and the links come from each test's own page (tests\Test.<Id>.md, the sections "Remediation
# action" and "Related links"): the same text Maester shows in its report. Empty when a page has no such section.
function Get-GuideSection {
    param([string] $Id, [string] $Heading)
    $page = Join-Path (Join-Path $packPath 'tests') "Test.$Id.md"
    if (-not (Test-Path -LiteralPath $page)) { return '' }
    $lines = @(Get-Content -LiteralPath $page)
    $out = New-Object System.Collections.Generic.List[string]
    $inside = $false
    foreach ($line in $lines) {
        if ($line -match '^#{2,6}\s+(.+?)\s*$') { $inside = ($Matches[1] -eq $Heading); continue }
        if ($line -match '^<!--') { $inside = $false; continue }
        if ($inside) { $out.Add($line) }
    }
    ($out -join "`n").Trim()
}
$flat = @(foreach ($row in $rows) {
        $text = "$($row.ResultDetail.TestResult)".Trim()
        if (-not $text) { $text = "$($row.ReasonDetail)".Trim() }
        [pscustomobject]@{
            Id = $row.Id; Title = $row.Title; Result = "$($row.Result)"; Severity = "$($row.Severity)"; Detail = $text
            Recommendation = (Get-GuideSection -Id "$($row.Id)" -Heading 'Remediation action')
            Links = (Get-GuideSection -Id "$($row.Id)" -Heading 'Related links')
        }
    })
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $folder 'results.json'), ($flat | ConvertTo-Json -Depth 5), $utf8)
$flat | Export-Csv -LiteralPath (Join-Path $folder 'results.csv') -NoTypeInformation -Encoding UTF8
$tenant = ''
if ($context -and $context.TenantId) { $tenant = $context.TenantId }
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('# Configuration Manager to Intune migration readiness: Microsoft 365 side')
$lines.Add('')
$lines.Add("Run: $($started.ToString('yyyy-MM-dd HH:mm')). Maester $($maester.Version). Tenant: $tenant. Read-only run.")
$lines.Add('')
$summaryCounts = @($flat | Group-Object Result | Sort-Object Name | ForEach-Object { "$($_.Name) $($_.Count)" }) -join ', '
$lines.Add("Tests: $($flat.Count). $summaryCounts")
foreach ($row in $flat) {
    $lines.Add('')
    $lines.Add("## $($row.Id) $($row.Title)")
    $lines.Add('')
    $lines.Add("**$($row.Result)**")
    $lines.Add('')
    $lines.Add($row.Detail)
}
$lines.Add('')
$lines.Add('These files name devices of the tenant. Keep them out of public places.')
[System.IO.File]::WriteAllLines((Join-Path $folder 'summary.md'), $lines, $utf8)

Write-Host ''
Write-Host "Pack finished in $(Get-Elapsed): $summaryCounts"
Write-Host "Results: $folder"
if ($maesterFolder) { Write-Host "Maester's own report: $maesterFolder" }
Write-Host 'These files name devices of the tenant. Keep them out of public places.'
