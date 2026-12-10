# Unit tests for the Word export. Made-up Contoso rows; the document is opened as a ZIP and its XML is parsed.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit.Word\SccmToolkit.Word.psd1') -Force
    Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
    function Read-TestDocx {
        param([string] $File)
        $zip = [System.IO.Compression.ZipFile]::OpenRead($File)
        try {
            $entry = $zip.GetEntry('word/document.xml')
            $reader = New-Object System.IO.StreamReader($entry.Open())
            try { $reader.ReadToEnd() } finally { $reader.Dispose() }
        }
        finally { $zip.Dispose() }
    }
    $script:Rows = @(
        [pscustomobject]@{ Id = 'SCT.CLOUD.004'; Name = 'Clients talk over HTTPS or Enhanced HTTP'; Area = 'Cloud attach'; Priority = 'High'; Status = 'Fail'; Summary = 'Plain HTTP is allowed <and> Enhanced HTTP is off.'; SiteCode = 'CON'; Verified = $true }
        [pscustomobject]@{ Id = 'SCT.SUP.003'; Name = 'Software update points use SSL'; Area = 'Software updates'; Priority = 'Medium'; Status = 'Warning'; Summary = 'One software update point does not use SSL.'; SiteCode = 'CON'; Verified = $false }
        [pscustomobject]@{ Id = 'SCT.INV.001'; Name = 'Hierarchy'; Area = 'Site inventory'; Priority = 'Low'; Status = 'Info'; Summary = 'One primary site.'; SiteCode = 'CON'; Verified = $false }
    )
}

Describe 'Export-SctWordReport' {
    It 'writes a document that is valid XML, with the findings first and text escaped' {
        $file = Join-Path $TestDrive 'assessment.docx'
        $path = Export-SctWordReport -Result $script:Rows -Path $file -PreparedFor 'Contoso'
        Test-Path -LiteralPath $path | Should -Be $true
        $xml = Read-TestDocx -File $path
        { [xml]$xml } | Should -Not -Throw
        $xml | Should -Match 'Prepared for Contoso'
        $xml | Should -Match 'Site CON'
        $xml | Should -Match '(?s)What needs attention.*SCT\.CLOUD\.004.*SCT\.SUP\.003.*All checks by area'
        $xml | Should -Match '&lt;and&gt;'
        $xml | Should -Match '2 of 3 checks have not yet been confirmed'
    }
    It 'adds a devices part from a folder of device results' {
        $devices = Join-Path $TestDrive 'devices'
        $null = New-Item -ItemType Directory -Path $devices
        [pscustomobject]@{ ComputerName = 'PC001'; RanAt = '2026-12-07T10:00:00'; Results = @([pscustomobject]@{ Id = 'SCT.DEV.002'; Name = 'Client service'; Status = 'Fail'; Summary = 'Stopped.' }) } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $devices 'PC001.json')
        $path = Export-SctWordReport -Result $script:Rows -Path (Join-Path $TestDrive 'with-devices.docx') -DeviceResultPath $devices
        $xml = Read-TestDocx -File $path
        { [xml]$xml } | Should -Not -Throw
        $xml | Should -Match '(?s)Devices.*PC001.*SCT\.DEV\.002'
    }
    It 'reads a results file and copes with a run that has no findings' {
        $json = Join-Path $TestDrive 'results.json'
        @($script:Rows | Where-Object { $_.Status -eq 'Info' }) | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $json
        $path = Export-SctWordReport -ResultPath $json -Path (Join-Path $TestDrive 'clean.docx')
        (Read-TestDocx -File $path) | Should -Match 'No check ended in Fail or Warning'
    }
    It 'reads the results file the run script writes (rows under Results), not only a bare list' {
        # The run script and Export-SctResult write one document: Tool, ModuleVersion, GeneratedAt, Results.
        # Until 0.1.1 that document was taken for a single row and the report came out empty.
        $json = Join-Path $TestDrive 'wrapped.json'
        [pscustomobject]@{ Tool = 'SccmToolkit'; ModuleVersion = '0.14.1'; GeneratedAt = '2026-12-08T09:00:00'; Results = $script:Rows } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $json
        $path = Export-SctWordReport -ResultPath $json -Path (Join-Path $TestDrive 'wrapped.docx')
        $xml = Read-TestDocx -File $path
        $xml | Should -Match 'SCT\.CLOUD\.004'
        $xml | Should -Match 'Site CON'
    }
    It 'names the source commit of the vendored Word writer' {
        (Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\src\SccmToolkit.Word\SctWordWriter.ps1') -Raw) | Should -Match 'Commit:\s+[0-9a-f]{7}'
    }
}

Describe 'Export-SctIntuneWordReport and the Intune section of Export-SctWordReport' {
    BeforeAll {
        $script:PackFile = Join-Path $TestDrive 'pack.json'
        Set-Content -LiteralPath $script:PackFile -Value '[{"Id":"MP.CMMIG.4002","Title":"A compliance policy exists","Result":"Failed","Severity":"High","Detail":"None found & <none>.","Recommendation":"Create one: [Compliance policies](https://learn.microsoft.com/intune/x)"},{"Id":"MP.CMMIG.2001","Title":"Devices are counted","Result":"Passed","Severity":"Info","Detail":"| Managed by | Devices |\n| --- | --- |\n| Intune only | 2 |"},{"Id":"MP.CMMIG.9001","Title":"Site version","Result":"Passed","Severity":"Medium","Detail":"site row"}]'
        $script:ReadDocx = {
            param($file)
            Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
            $zip = [System.IO.Compression.ZipFile]::OpenRead($file)
            try { $reader = New-Object System.IO.StreamReader(($zip.Entries | Where-Object { $_.FullName -eq 'word/document.xml' }).Open()); $text = $reader.ReadToEnd(); $reader.Dispose() } finally { $zip.Dispose() }
            $text
        }
    }
    It 'writes the Intune document: valid XML, left behind, what to do, no site rows' {
        $left = @([pscustomobject]@{ Item = 'Devices still tied to the site'; State = 'Still to do'; Found = '3 co-managed'; WhatToDo = 'Move them.'; Source = 'MP.CMMIG.2001' })
        $out = Join-Path $TestDrive 'Intune.docx'
        Export-SctIntuneWordReport -PackResultPath $script:PackFile -Path $out -LeftBehind $left -PreparedFor 'Contoso' | Out-Null
        $xml = & $script:ReadDocx $out
        { [xml]$xml } | Should -Not -Throw
        $xml | Should -Match 'Left behind'
        $xml | Should -Match 'Still to do'
        $xml | Should -Match 'Compliance policies \(https://learn.microsoft.com/intune/x\)'
        $xml | Should -Match 'None found &amp; &lt;none&gt;'
        $xml | Should -Match 'Managed by: Devices'
        $xml | Should -Not -Match 'MP\.CMMIG\.9001'
    }
    It 'leaves the Left behind section out when no lines are given' {
        $out = Join-Path $TestDrive 'Intune2.docx'
        Export-SctIntuneWordReport -PackResultPath $script:PackFile -Path $out | Out-Null
        (& $script:ReadDocx $out) | Should -Not -Match 'Left behind'
    }
    It 'adds the Intune tests that need attention to the site document when -PackResultPath is given' {
        $rows = @([pscustomobject]@{ Id = 'SCT.SITE.001'; Name = 'Site version'; Area = 'Site'; Priority = 'Medium'; Status = 'Pass'; Summary = 'ok'; SiteCode = 'CON'; Verified = $false })
        $out = Join-Path $TestDrive 'Co.docx'
        Export-SctWordReport -Result $rows -PackResultPath $script:PackFile -Path $out | Out-Null
        $xml = & $script:ReadDocx $out
        { [xml]$xml } | Should -Not -Throw
        $xml | Should -Match 'Intune and Microsoft Entra'
        $xml | Should -Match 'A compliance policy exists \(MP\.CMMIG\.4002\)'
    }
}

Describe 'Export-SctWordReport -WhatToDo' {
    It 'adds the advice for Fail and Warning rows and leaves the column out without the table' {
        $out = Join-Path $TestDrive 'advice.docx'
        Export-SctWordReport -Result $script:Rows -Path $out -WhatToDo @{ 'SCT.CLOUD.004' = 'Turn on Enhanced HTTP.' } | Out-Null
        $xml = Read-TestDocx -File $out
        { [xml]$xml } | Should -Not -Throw
        $xml | Should -Match 'What to do'
        $xml | Should -Match 'Turn on Enhanced HTTP\.'
        $plain = Join-Path $TestDrive 'no-advice.docx'
        Export-SctWordReport -Result $script:Rows -Path $plain | Out-Null
        (Read-TestDocx -File $plain) | Should -Not -Match 'What to do'
    }
}
