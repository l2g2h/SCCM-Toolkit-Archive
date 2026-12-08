# Tests for the generated Maester pack maester-pack/configmgr-site: it must be in step with the site module.
# The pack's behaviour inside Maester is checked by the workflow job that runs Test-MtPack on it.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit\SccmToolkit.psd1') -Force
    $script:PackTests = Join-Path $PSScriptRoot '..\maester-pack\configmgr-site\tests'
    $script:Checks = @(Get-SctCheck)
}

Describe 'Configuration Manager site pack (generated)' {
    It 'has one test file and one page for every site check, and no others' {
        $scripts = @(Get-ChildItem -LiteralPath $script:PackTests -Filter 'Test.MP.CMSITE.*.ps1')
        $pages = @(Get-ChildItem -LiteralPath $script:PackTests -Filter 'Test.MP.CMSITE.*.md')
        $scripts.Count | Should -Be $script:Checks.Count
        $pages.Count | Should -Be $script:Checks.Count
        foreach ($check in $script:Checks) {
            $parts = $check.Id -split '\.'
            $file = Join-Path $script:PackTests ("Test.MP.CMSITE.{0}{1}.ps1" -f $parts[1], $parts[2])
            Test-Path -LiteralPath $file | Should -Be $true
        }
    }
    It 'passes each check''s priority to the helper, sets no fixed severity, and tags the check Id' {
        foreach ($check in $script:Checks) {
            $parts = $check.Id -split '\.'
            $text = Get-Content -LiteralPath (Join-Path $script:PackTests ("Test.MP.CMSITE.{0}{1}.ps1" -f $parts[1], $parts[2])) -Raw
            # Severity is set at run time: Maester lets a severity in the attribute win over the row's, which
            # made Info rows show the check's priority (found by tests/SitePack.OfflineRun.ps1).
            $text | Should -Not -Match "Severity = '"
            $text | Should -Match ([regex]::Escape("Invoke-CmSiteImportedCheck -Id '$($check.Id)' -Priority '$($check.Priority)'"))
            $text | Should -Match ([regex]::Escape("'$($check.Id)'"))
        }
    }
    It 'writes no fix ratings until the maintainer has accepted them' {
        $all = (Get-ChildItem -LiteralPath $script:PackTests -Filter 'Test.MP.CMSITE.*.ps1' | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw }) -join "`n"
        $all | Should -Not -Match 'UserImpact'
        $all | Should -Not -Match 'ImplementationCost'
    }
}
