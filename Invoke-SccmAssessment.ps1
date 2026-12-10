<#
.SYNOPSIS
Runs the whole SCCM-Toolkit assessment with one command and writes the results into an Output folder.

.DESCRIPTION
WHAT IT DOES, in five numbered steps that are shown on screen as they happen:
  1. Checks the requirements (PowerShell version, CIM available, the module files are present).
  2. Shows who is running it and against which server.
  3. Connects to the SMS Provider and finds the site code.
  4. Runs every check, printing one line per check as it finishes.
  4b. Reads the full listings for the site documentation (unless -NoDocumentation).
  5. Writes the results to <OutputRoot>\<yyyyMMdd-HHmmss>\ and prints a summary.

WHAT IT CHANGES: nothing on the site. It only reads. On this computer it creates the Output folder and the
files in it. Nothing is installed: the checks need no extra modules.

FILES IT WRITES
  results.json     every result row, for Import-SctResult and Compare-SctResult
  results.csv      the same rows, flat, for Excel
  assessment.html  one page to read or send, findings first
  summary.md       counts, the findings that need attention, and the run details

All four hold server names, the site code and sometimes account names. Keep them out of public places.
The Output folder is listed in .gitignore so it cannot be committed to this repository by accident.

WHERE TO RUN IT: on the site server, or on a Windows computer that can reach the SMS Provider (WinRM).
WHO CAN RUN IT: a Configuration Manager administrative user that can read the site (Read-only Analyst is the
intent; not yet confirmed as sufficient).

.PARAMETER SiteServer
Server that hosts the SMS Provider. Default: localhost (run on the site server).

.PARAMETER SiteCode
Three-character site code. Found automatically when left out.

.PARAMETER Credential
Another account to read the site with. Only used for a remote -SiteServer.

.PARAMETER OutputRoot
Folder under which a time-stamped run folder is created. Default: .\Output in the folder you run from.

.PARAMETER Title
Heading of the HTML page. Default: "Configuration Manager assessment".

.PARAMETER Quiet
Show only the final summary instead of every step and check.

.PARAMETER NoDocumentation
Leave out the site documentation. By default every run also reads the full listings of the site (applications
with deployment types, packages, task sequences, collections, deployments, update settings, roles, boundaries,
administrators and more) and writes them to <run folder>\documentation: a front page, a page per group, and
a CSV and a JSON file per listing. That takes extra reads and extra time (about a second per ten applications);
use this switch for a quick run.

.PARAMETER PassThru
Also return the result rows, to keep working with them in the same session.

.EXAMPLE
.\Invoke-SccmAssessment.ps1

On the site server. Results go to .\Output\<time stamp>\.

.EXAMPLE
.\Invoke-SccmAssessment.ps1 -SiteServer cm01.contoso.com -Credential (Get-Credential) -Title 'Contoso assessment'

.EXAMPLE
$rows = .\Invoke-SccmAssessment.ps1 -PassThru -Quiet
$rows | Where-Object Status -in Fail, Warning

.NOTES
Works in Windows PowerShell 5.1 and PowerShell 7. MIT License. Full documentation: docs\02-using.md.
#>
[CmdletBinding()]
param(
    [string] $SiteServer = 'localhost',
    [string] $SiteCode,
    [System.Management.Automation.PSCredential] $Credential,
    [string] $OutputRoot = (Join-Path (Get-Location) 'Output'),
    [string] $Title = 'Configuration Manager assessment',
    [switch] $Quiet,
    [switch] $PassThru,
    [switch] $NoDocumentation
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$started = Get-Date

# One place for screen output, so -Quiet can silence the running commentary but never the summary or errors.
function Write-Step {
    param([string] $Text, [switch] $Always)
    if ($Always -or -not $Quiet) { Write-Host $Text }
}
function Get-Elapsed { '{0:N0}s' -f ((Get-Date) - $started).TotalSeconds }

# ---- Step 1: requirements ------------------------------------------------------------------------------
Write-Step "[1/5] Checking requirements"
if ($PSVersionTable.PSVersion -lt [version]'5.1') {
    throw "PowerShell 5.1 or later is needed. This is $($PSVersionTable.PSVersion)."
}
# The checks read WMI through CIM, which exists only on Windows.
if (-not (Get-Command Get-CimInstance -ErrorAction SilentlyContinue)) {
    throw 'Get-CimInstance is not available. Run this on Windows: the checks read the SMS Provider over CIM.'
}
$manifest = Join-Path $PSScriptRoot 'src\SccmToolkit\SccmToolkit.psd1'
if (-not (Test-Path -LiteralPath $manifest)) {
    throw "Module not found at $manifest. Keep this script in the repository folder, next to the src folder."
}
# Import without -Force when the same copy is already loaded, so a session that prepared the module keeps it.
$loaded = Get-Module SccmToolkit | Where-Object { $_.Path -and (Split-Path $_.Path) -eq (Split-Path $manifest) }
if (-not $loaded) { Import-Module $manifest -Force }
$module = Get-Module SccmToolkit | Select-Object -First 1
Write-Step "      PowerShell $($PSVersionTable.PSVersion); SccmToolkit $($module.Version); nothing to install. ($(Get-Elapsed))"

# ---- Step 2: who and where -----------------------------------------------------------------------------
Write-Step "[2/5] Run details"
$runAs = [Environment]::UserName
if ($Credential) { $runAs = $Credential.UserName }
$elevated = $null
try {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $elevated = (New-Object Security.Principal.WindowsPrincipal $identity).IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)
}
catch { $elevated = $null }   # not Windows, or the call is not allowed: unknown is fine, it is only shown
Write-Step "      Server: $SiteServer   Account: $runAs   Elevated: $elevated"
Write-Step "      Read-only: this run sends SELECT queries only and changes nothing on the site."

# ---- Step 3: connect -----------------------------------------------------------------------------------
Write-Step "[3/5] Connecting to the SMS Provider"
$session = $null
$common = @{ SiteServer = $SiteServer }
if ($Credential) {
    if ($SiteServer -in @('localhost', '.', $env:COMPUTERNAME)) {
        Write-Warning '-Credential is ignored for a local run. Start PowerShell as that account instead.'
    }
    else {
        $session = New-CimSession -ComputerName $SiteServer -Credential $Credential
        $common['CimSession'] = $session
    }
}
try {
    if (-not $SiteCode) {
        try { $SiteCode = Get-SctSiteCode @common }
        catch {
            throw ("Could not find a site on '$SiteServer': $($_.Exception.Message)`n" +
                "  - Is this the server that hosts the SMS Provider (often the site server)?`n" +
                "  - Does the account have a Configuration Manager role on the site?`n" +
                "  - For a remote server: is WinRM reachable? Running on the server itself avoids that.")
        }
    }
    Write-Step "      Site code: $SiteCode ($(Get-Elapsed))"

    # ---- Step 4: run the checks ------------------------------------------------------------------------
    $checks = @(Get-SctCheck)
    Write-Step "[4/5] Running $($checks.Count) checks"
    $results = New-Object System.Collections.Generic.List[object]
    # Rows arrive one at a time, so each check can be shown as it finishes.
    # Invoke-SctAssessment tests access first and warns here, on screen, about any checks it will skip.
    Invoke-SctAssessment @common -SiteCode $SiteCode | ForEach-Object {
        $results.Add($_)
        if (-not $Quiet) {
            Write-Progress -Activity 'SCCM-Toolkit assessment' -Status "$($_.Id) $($_.Name)" -PercentComplete ([math]::Min(100, 100 * $results.Count / $checks.Count))
            Write-Host ('      {0,-8} {1,-15} {2}' -f $_.Status, $_.Id, $_.Name)
        }
    }
    if (-not $Quiet) { Write-Progress -Activity 'SCCM-Toolkit assessment' -Completed }
    Write-Step "      Done. ($(Get-Elapsed))"

    # ---- The full listings for the site documentation (on unless -NoDocumentation) ---------------------
    # Read here, while the connection is open. A failure never stops the assessment: it is reported and
    # the run goes on without the documentation.
    $inventory = $null
    if (-not $NoDocumentation) {
        Write-Step "      Reading the full listings for the site documentation (applications take longest; -NoDocumentation leaves this out)"
        try {
            $inventory = Get-SctSiteInventory @common -SiteCode $SiteCode
            $notRead = @($inventory.Listings | Where-Object { $_.Status -eq 'NotRead' }).Count
            Write-Step "      $(@($inventory.Listings).Count) listings read, $notRead could not be read. ($(Get-Elapsed))"
        }
        catch { Write-Warning "The site documentation could not be read and is left out: $($_.Exception.Message)" }
    }
}
finally {
    if ($session) { Remove-CimSession $session }
}

# ---- Step 5: write the results -------------------------------------------------------------------------
Write-Step "[5/5] Writing results"
$stamp = $started.ToString('yyyyMMdd-HHmmss')
$folder = Join-Path $OutputRoot $stamp
[void](New-Item -ItemType Directory -Path $folder -Force)
$jsonPath = Join-Path $folder 'results.json'
$csvPath = Join-Path $folder 'results.csv'
$htmlPath = Join-Path $folder 'assessment.html'
$summaryPath = Join-Path $folder 'summary.md'

[void]($results | Export-SctResult -Path $jsonPath)
[void]($results | Export-SctHtmlReport -Path $htmlPath -Title $Title)
# CSV cannot hold nested data, so Data is written as one line of JSON per row.
$results | ForEach-Object {
    [pscustomobject]@{
        Id = $_.Id; Name = $_.Name; Area = $_.Area; Priority = $_.Priority; Status = $_.Status; Summary = $_.Summary
        SiteCode = $_.SiteCode; DataSource = $_.DataSource; Verified = $_.Verified; Source = $_.Source
        Data = ($_.Data | ConvertTo-Json -Depth 6 -Compress); CheckedAt = ([datetime]$_.CheckedAt).ToString('o')
    }
} | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8

$documentation = $null
if ($null -ne $inventory) {
    $documentation = $inventory | Export-SctSiteInventory -Path (Join-Path $folder 'documentation') -Title "${Title}: site documentation"
}

$counts = [ordered]@{}
foreach ($status in @('Fail', 'Warning', 'Investigate', 'Skipped', 'Info', 'Pass')) {
    $counts[$status] = @($results | Where-Object { [string]$_.Status -eq $status }).Count
}
$unverified = @($results | Where-Object { -not $_.Verified }).Count
$attention = @($results | Where-Object { [string]$_.Status -in @('Fail', 'Warning', 'Investigate', 'Skipped') })
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("# $Title")
$lines.Add('')
$lines.Add("- Run: $($started.ToString('yyyy-MM-dd HH:mm')) by $runAs")
$lines.Add("- Server: $SiteServer, site code: $SiteCode")
$lines.Add("- SccmToolkit $($module.Version), PowerShell $($PSVersionTable.PSVersion)")
$lines.Add("- Checks: $($results.Count). " + (($counts.Keys | ForEach-Object { "${_}: $($counts[$_])" }) -join ', '))
$lines.Add("- Not yet verified against a live site: $unverified of $($results.Count) checks. Compare their findings with the console.")
$lines.Add('- Read-only run: nothing was changed on the site.')
$lines.Add('')
$lines.Add('## Needs attention')
$lines.Add('')
if ($attention.Count -eq 0) { $lines.Add('Nothing.') }
foreach ($row in $attention) { $lines.Add("- **$($row.Status)** $($row.Id) $($row.Name): $($row.Summary)") }
$lines.Add('')
$lines.Add('## Files')
$lines.Add('')
$lines.Add('- `assessment.html`: the report to read or send')
$lines.Add('- `results.json`: for `Import-SctResult` and `Compare-SctResult`')
$lines.Add('- `results.csv`: the same rows for Excel')
if ($documentation) {
    $lines.Add('- `documentation\index.html`: the site documentation, object by object (applications, collections, updates, the site itself), with a CSV and a JSON file per listing in `documentation\data`')
}
$lines.Add('')
$lines.Add('These files hold server names, the site code and sometimes account names. Keep them out of public places.')
[System.IO.File]::WriteAllLines($summaryPath, $lines, (New-Object System.Text.UTF8Encoding($false)))

Write-Step '' -Always
Write-Step ("Assessment of site $SiteCode finished in $(Get-Elapsed): " + (($counts.Keys | ForEach-Object { "${_} $($counts[$_])" }) -join ', ')) -Always
if ($counts['Investigate'] -gt 0) {
    Write-Warning "$($counts['Investigate']) check(s) could not read what they need (status Investigate). That is about access or about the check, not a finding about the site. See summary.md."
}
$couldNotRun = @($results | Where-Object { [string]$_.Status -eq 'Investigate' -and [string]$_.Summary -like 'Could not run:*' }).Count
if ($couldNotRun -gt 0) {
    Write-Warning "$couldNotRun check(s) could not run because this account lacks the access they need. The site was not judged on those points. See summary.md for which and why."
}
Write-Step "Results: $folder" -Always
Write-Step "Open:    $htmlPath" -Always
if ($documentation) { Write-Step "Site documentation: $($documentation.Index) ($($documentation.Read) listings with rows, $($documentation.Empty) empty, $($documentation.NotRead) not read)" -Always }
Write-Step 'These files hold server names and the site code. Keep them out of public places.' -Always

if ($PassThru) { $results }
