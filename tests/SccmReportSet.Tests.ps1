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
        ($r.Files -join ',') | Should -Be 'findings.html,site-documentation.html,combined.html,devices.html,Assessment.docx'
        foreach ($f in $r.Files) { Test-Path -LiteralPath (Join-Path $r.Folder $f) | Should -Be $true }
        (Get-Content -LiteralPath $r.Index -Raw) | Should -Match 'Prepared for Contoso'
    }
    It 'stops with a clear message when the results file is missing' {
        { & $script:Script -ResultPath (Join-Path $TestDrive 'nothing.json') 6>$null } | Should -Throw
    }
}
