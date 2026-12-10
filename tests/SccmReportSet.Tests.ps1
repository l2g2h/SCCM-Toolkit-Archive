# Test for Export-SccmReportSet.ps1: made-up Contoso rows in, one folder of linked reports out.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit\SccmToolkit.psd1') -Force
    $script:Script = Join-Path $PSScriptRoot '..\Export-SccmReportSet.ps1'
    $script:Run = Join-Path $TestDrive 'run'
    $script:Devices = Join-Path $TestDrive 'devices'
    $null = New-Item -ItemType Directory -Path $script:Run, $script:Devices
    @(
        [pscustomobject]@{ Id = 'SCT.CLOUD.004'; Name = 'Clients talk over HTTPS or Enhanced HTTP'; Area = 'Cloud attach'; Priority = 'High'; Status = 'Fail'; Summary = 'Plain HTTP is allowed <b>.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $true; VerifiedOn = '2603'; Data = [pscustomobject]@{ HttpAllowed = $true }; CheckedAt = '2026-12-07T10:00:00' }
        [pscustomobject]@{ Id = 'SCT.INV.001'; Name = 'Hierarchy'; Area = 'Site inventory'; Priority = 'Low'; Status = 'Info'; Summary = 'One primary site.'; SiteCode = 'CON'; Source = ''; DataSource = 'Documented'; Verified = $false; VerifiedOn = ''; Data = [pscustomobject]@{ Sites = 1 }; CheckedAt = '2026-12-07T10:00:00' }
    ) | Export-SctResult -Path (Join-Path $script:Run 'results.json') | Out-Null
    Set-Content -LiteralPath (Join-Path $script:Run 'pack.json') -Value '[{"Id":"MP.CMMIG.2001","Title":"Devices are enrolled","Result":"Passed","Severity":"High","Detail":"ok"}]'
    Set-Content -LiteralPath (Join-Path $script:Devices 'PC001.json') -Value '{"Tool":"SccmToolkit.Device","Version":"0.2.0","ComputerName":"PC001","RanAt":"2026-12-07T10:00:00","Results":[{"Id":"SCT.DEV.002","Name":"Client service","Status":"Fail","Summary":"Stopped."}],"Repairs":[]}'
}

Describe 'Export-SccmReportSet.ps1' {
    It 'writes the summary page and only the reports it was given data for' {
        $r = & $script:Script -ResultPath (Join-Path $script:Run 'results.json') -Path (Join-Path $TestDrive 'plain') -NoWord 6>$null
        ($r.Files -join ',') | Should -Be 'findings.html,site-documentation.html'
        $page = Get-Content -LiteralPath $r.Index -Raw
        $page | Should -Match 'href="findings.html"'
        $page | Should -Not -Match 'href="devices.html"'
        $page | Should -Match '&lt;b&gt;'
        $page | Should -Match '1 of 2 checks have not yet been confirmed'
    }
    It 'adds the combined page, the device report and the Word document when asked' {
        $r = & $script:Script -ResultPath (Join-Path $script:Run 'results.json') -PackResultPath (Join-Path $script:Run 'pack.json') -DeviceResultPath $script:Devices -PreparedFor 'Contoso' 6>$null
        ($r.Files -join ',') | Should -Be 'findings.html,site-documentation.html,combined.html,intune.html,devices.html,Assessment.docx'
        foreach ($f in $r.Files) { Test-Path -LiteralPath (Join-Path $r.Folder $f) | Should -Be $true }
        (Get-Content -LiteralPath $r.Index -Raw) | Should -Match 'Prepared for Contoso'
    }
    It 'picks the scenario from the files given and names it on the summary page' {
        $r = & $script:Script -ResultPath (Join-Path $script:Run 'results.json') -Path (Join-Path $TestDrive 's1') -NoWord 6>$null
        $r.Scenario | Should -Be 'Site'
        $r = & $script:Script -ResultPath (Join-Path $script:Run 'results.json') -PackResultPath (Join-Path $script:Run 'pack.json') -Path (Join-Path $TestDrive 's2') -NoWord 6>$null
        $r.Scenario | Should -Be 'CoManagement'
        ($r.Files -join ',') | Should -Be 'findings.html,site-documentation.html,combined.html,intune.html'
        (Get-Content -LiteralPath $r.Index -Raw) | Should -Match 'Scenario: CoManagement'
    }
    It 'writes the Intune scenario without any site file: the Intune page with Left behind, its Word document, no site pages' {
        $r = & $script:Script -PackResultPath (Join-Path $script:Run 'pack.json') -DeviceResultPath $script:Devices -Path (Join-Path $TestDrive 's3') 6>$null
        $r.Scenario | Should -Be 'Intune'
        ($r.Files -join ',') | Should -Be 'intune.html,devices.html,Intune.docx'
        Test-Path -LiteralPath (Join-Path $r.Folder 'findings.html') | Should -Be $false
        Test-Path -LiteralPath (Join-Path $r.Folder 'Assessment.docx') | Should -Be $false
        (Get-Item -LiteralPath (Join-Path $r.Folder 'Intune.docx')).Length | Should -BeGreaterThan 2000
        $page = Get-Content -LiteralPath (Join-Path $r.Folder 'intune.html') -Raw
        $page | Should -Match 'MP\.CMMIG\.2001'
        $page | Should -Match '<h2>Left behind</h2>'
        $page | Should -Match 'Configuration Manager client still installed'
    }
    It 'leaves the Word document out of the Intune scenario with -NoWord' {
        $r = & $script:Script -PackResultPath (Join-Path $script:Run 'pack.json') -Path (Join-Path $TestDrive 's3b') -NoWord 6>$null
        ($r.Files -join ',') | Should -Be 'intune.html'
        (Get-Content -LiteralPath (Join-Path $r.Folder 'intune.html') -Raw) | Should -Match 'Not checked'
        (Get-Content -LiteralPath $r.Index -Raw) | Should -Match 'no Configuration Manager site'
    }
    It 'leaves the site rows out when the Site scenario is asked for with an Intune file, and refuses a scenario without its file' {
        $r = & $script:Script -Scenario Site -ResultPath (Join-Path $script:Run 'results.json') -PackResultPath (Join-Path $script:Run 'pack.json') -Path (Join-Path $TestDrive 's4') -NoWord 6>$null
        ($r.Files -join ',') | Should -Be 'findings.html,site-documentation.html'
        { & $script:Script -Scenario CoManagement -ResultPath (Join-Path $script:Run 'results.json') -Path (Join-Path $TestDrive 's5') 6>$null } | Should -Throw
        { & $script:Script -Path (Join-Path $TestDrive 's6') 6>$null } | Should -Throw
    }
    It 'stops with a clear message when the results file is missing' {
        { & $script:Script -ResultPath (Join-Path $TestDrive 'nothing.json') 6>$null } | Should -Throw
    }
}
