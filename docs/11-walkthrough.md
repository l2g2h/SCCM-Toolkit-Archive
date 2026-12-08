# Start to finish: from one PC to a report

A walkthrough of the device module for someone who has not used it. Reference detail is in
[10-device-checks.md](10-device-checks.md). Every step here is written from how the module is built;
**none of it has been run on a real device yet**, so treat the first run as a test.

The order: look at one PC, decide which repairs (if any) you want, make the files for your delivery route,
deploy to a few devices, gather the results, read the report.

## The one rule to keep in mind

Checks never change anything. A repair or a removal runs only when you name it, in one of three places:

| Where you name it | When to use it |
|---|---|
| `-Repair <names>` on the command line | Working on one PC by hand |
| `-Repair <names>` when you export | Files for Intune, Configuration Manager or Group Policy |
| The `Repair` line in the DEFAULTS block at the top of `SccmToolkit.Device.psm1` | You want a copy of the script that always allows the same repairs |

There is no settings file. Limits and paths are set in the same block at the top of the script.

## Step 1. Get the toolkit onto a PC

In PowerShell opened as administrator (Start > type PowerShell > right-click > Run as administrator). The folder
is named for the version; the downloaded zip is deleted at the end.

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
$v = 'SCCM-Toolkit-v14'
$zip = "$env:TEMP\$v.zip"
Invoke-WebRequest https://github.com/l2g2h/SCCM-Toolkit/archive/refs/heads/main.zip -OutFile $zip
Expand-Archive $zip -DestinationPath "$env:TEMP\$v-unpack" -Force
Move-Item "$env:TEMP\$v-unpack\SCCM-Toolkit-main" "C:\$v"
Remove-Item $zip, "$env:TEMP\$v-unpack" -Recurse -Force
Import-Module "C:\$v\src\SccmToolkit.Device\SccmToolkit.Device.psd1" -Force
```

## Step 2. Look at one PC (changes nothing)

```powershell
Invoke-SctDeviceCheck | Format-Table Id, Priority, Status, Summary -Wrap
```

Read the Status column:

| Word | Meaning | What to do |
|---|---|---|
| Fail | Broken now | Fix it, by hand or with the repair named in the row's `Repair` column |
| Warning | Needs a decision or cleanup | Decide |
| Investigate | The check could not read what it needs | Look at the summary; usually access, or wording the check does not know |
| Info | A fact, no judgement | Read it |
| Pass | Looked, nothing to do | Nothing |
| Skipped | Nothing to judge (for example: no Configuration Manager client on this PC) | Nothing |

The run also wrote two files to `C:\ProgramData\SccmToolkit\Device` (a hidden folder: type the path into the
File Explorer address bar): `results.json` (everything) and `device.log` (one line per run and per repair).

## Step 3. See what a repair would do, then run it

```powershell
Get-SctDeviceRepair | Format-Table -Wrap                                   # what exists
Invoke-SctDeviceCheck -Repair ClientService, ProvisioningMode -WhatIf     # shows, changes nothing
Invoke-SctDeviceCheck -Repair ClientService                               # runs it, only if the check found the problem
Invoke-SctDeviceCheck -Repair HardwareInventory -Force                    # runs it even if the check is content
```

What happened is in `device.log` and under `Repairs` in `results.json`: `Ran`, `NotNeeded`, `WhatIf`, `Declined`
or `Failed`, with a message.

## Step 4. Change a limit (optional)

Open `C:\SCCM-Toolkit-v14\src\SccmToolkit.Device\SccmToolkit.Device.psm1` in an editor. The DEFAULTS block is at
the top; each line has a comment saying what it does. For example:

```powershell
    MaxHardwareInventoryDays = 14
    MinFreeDiskGB            = 20
    ResultShare              = '\server\share\SccmToolkit'
```

Save, then load it again: `Import-Module "C:\SCCM-Toolkit-v14\src\SccmToolkit.Device\SccmToolkit.Device.psd1" -Force`.

`ResultShare` makes every run also copy its results file to that share as `<computer name>.json`. The share
needs write access for the account the script runs as (for Intune and Group Policy that is the computer
account). For another customer's values, keep a separate copy of the toolkit folder.

## Step 5. Make the files for your delivery route

```powershell
Export-SctDeviceScript -OutputPath C:\SCCM-Toolkit-v14\out                 # asks where it will be used
Export-SctDeviceScript -Target IntuneRemediation -Repair ClientService -OutputPath C:\SCCM-Toolkit-v14\out
```

Each export writes a folder named after the route, with the script file or files and a `README.txt`. The files
carry the limits and paths of the DEFAULTS block as it is when you export, so do step 4 first.

### Intune Remediations

1. Intune admin center (https://intune.microsoft.com) > **Devices** > **Manage devices** > **Scripts and remediations** > **Remediations** tab > **Create script package**.
2. Basics: give it a name.
3. Settings: **Detection script file** = `Detect-SccmToolkitDevice.ps1`. **Remediation script file** =
   `Remediate-SccmToolkitDevice.ps1` (only present when you named repairs at export).
   **Run this script using the logged-on credentials** = No. **Run script in 64-bit PowerShell** = Yes.
4. Assignments: a small test group first. Pick a schedule (daily is Intune's default).
5. Results: the same page > select the package > **Device status**. The column with the script output shows one
   line such as `SccmToolkit device 0.1.0: Fail=1 Pass=9 Info=6 | SCT.DEV.002 Fail`.

With no repair named, the package only reports. With a repair named, Intune runs the repair file on the devices
where the detect file found that problem.

### Configuration Manager Run Scripts

1. Console > **Software Library** > **Scripts** > **Create Script** > import `SccmToolkit-Device.ps1`.
2. A second administrator approves it: **Software Library** > **Scripts** > select it > **Approve/Deny**.
3. Run it: **Assets and Compliance** > **Device Collections** > right-click a collection > **Run Script**.
4. Results: **Monitoring** > **Script Status**.

### Intune Win32 app or Configuration Manager package

The folder holds `SccmToolkit-Device.ps1`, `Install.cmd` and `README.txt` (install command and detection rule).
For Intune, wrap the folder with Microsoft's Win32 Content Prep Tool first, then **Apps** > **Windows** > **Add**
> **Windows app (Win32)**.

### Group Policy

Copy `SccmToolkit-Device.ps1` to a share computer accounts can read. Group Policy Management > edit the policy >
**Computer Configuration** > **Policies** > **Windows Settings** > **Scripts** > **Startup** > **PowerShell
Scripts** tab > **Add**. The `README.txt` also gives a scheduled-task alternative.

## Step 6. Gather the results into one report

When devices copy their results to a share (`ResultShare`), one command turns the folder into a report:

```powershell
Export-SctDeviceReport -Path \\server\share\SccmToolkit -OutputPath C:\SCCM-Toolkit-v14\devices
```

Open `devices.html`: a line per device, a count per check, every row that needs a look, and the repairs that ran.
`devices.csv` has one line per device and check for Excel.

## Step 7. Removing the client (when the project reaches that point)

Read [10-device-checks.md](10-device-checks.md#removing-the-client-changes-each-only-when-named) first.
In short, on one PC:

```powershell
Invoke-SctDeviceCheck -Repair RemoveClient -WhatIf        # shows what would happen
Invoke-SctDeviceCheck -Repair RemoveClient                # Microsoft's supported uninstall, then verifies
Invoke-SctDeviceCheck | Where-Object Id -eq 'SCT.DEV.017' | Format-List Status, Summary     # what is left
Invoke-SctDeviceCheck -Repair RemoveClientFolders, RemoveClientRegistry, RemoveClientCertificates   # optional clean-up
```

Before removing clients anywhere, check on the site that nothing will put them back: site checks SCT.CLIENT.001
(automatic client push) and SCT.CLIENT.004 (software update-based installation).

## Where the results must not go

Results name computers, the site code, a management point and possibly a WSUS server. Keep results files and
reports out of public places, tickets that customers of other companies can read, and this repository.
