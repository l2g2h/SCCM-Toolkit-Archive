# Word export (module SccmToolkit.Word)

State: first version, 0.1.0, a draft. Unit-tested with made-up rows; the sample validates as a Word document and
renders correctly in LibreOffice. **Not yet opened in Microsoft Word on real results.**

## What it writes

One landscape document from the rows of an assessment run:

1. Cover: title, site code, date, "Prepared for" and "Prepared by" when given.
2. At a glance: how many checks ended in each result.
3. What needs attention: every Fail, Warning and could-not-be-judged row, most urgent first, with its priority.
4. All checks by area: one table per area.
5. Devices (only with `-DeviceResultPath`): one line per device, then the device findings.
6. About these results: how many checks are not yet confirmed against the console.

The layout follows the Copilot readiness document of the Maester fork so the two read alike. Result words in the
document: Fail, Warning, Could not be judged (Investigate), Pass, For information (Info), Nothing to judge (Skipped).

## Use it

```powershell
Import-Module .\src\SccmToolkit.Word\SccmToolkit.Word.psd1 -Force
Export-SctWordReport -ResultPath .\Output\<time stamp>\results.json -Path .\Output\<time stamp>\Assessment.docx -PreparedFor 'Contoso' -PreparedBy 'Your name'
Export-SctWordReport -ResultPath .\Output\<time stamp>\results.json -Path .\Assessment.docx -DeviceResultPath \\server\share\SccmToolkit
```

No installation of Word is needed. `-AccentColor` takes six hexadecimal digits for the headings and table headers.
The document holds server, account and computer names from the run: keep it out of public places.

## Where the Word writer comes from, and the rule that keeps it in step

The low-level writer (paragraphs, runs, tables, the .docx package) is a copy of five functions from
https://github.com/l2g2h/maester-secure-score (folder `powershell/internal/report/word`, MIT). The copy is the
file `src/SccmToolkit.Word/SctWordWriter.ps1`; its header names the commit it was copied from.

- Do not edit the copied functions here. Change them in the fork, then copy again and update the commit in the header.
- Whenever the writer changes in either repository, the other is told, so every place that uses it gets the
  improvement (maintainer's rule, 2026-12-07).
- What the copy changes, and nothing else: the byte order mark is removed, three characters outside ASCII are written
  as escapes, and the compression assembly is loaded for Windows PowerShell 5.1. Both fixes were taken into the
  source (its commit e413719); the copy was made again from that commit on 2026-12-08 and now differs only by
  the byte order mark.
- Not copied: hyperlinks, the cover picture, HTML-to-Word conversion. Copy `Get-MtWordLink`, `Get-MtWordImageSize`
  and `ConvertFrom-MtWordHtml` the same way when they are needed.

Licence note for the maintainer to judge: the fork's LICENSE file is Maester's (MIT, Copyright (c) 2024 Maester
Team). The Word writer was added in the fork, not by the Maester team; the copy keeps the MIT notice and names the
source.

## Choices made in this draft, for the maintainer to confirm or change

| Choice | Value now |
|---|---|
| One document, not one per audience | One |
| Info rows | Listed in the area tables, not in "What needs attention" |
| Site documentation (what is there) in Word | Not included; the HTML page and JSON hold it |
| Intune pack results in Word | Built 2026-12-09, first version: `Export-SctIntuneWordReport -PackResultPath <results.json> -Path Intune.docx [-LeftBehind (Get-SctLeftBehind ...)]` writes the Intune document; `Export-SctWordReport -PackResultPath` adds the Intune tests that need attention to the site document. `Export-SccmReportSet.ps1` does both, by scenario. Not yet opened in Microsoft Word |
| Branding file and cover picture | Not included |
