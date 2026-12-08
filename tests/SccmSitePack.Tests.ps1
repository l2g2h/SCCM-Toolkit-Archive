# Tests for the generated "imported site assessment" tests (MP.CMMIG.9xxx) of the Maester pack: they must be in
# step with the site module. Their behaviour inside Maester is checked by tests/SitePack.OfflineRun.ps1.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit\SccmToolkit.psd1') -Force
    $script:PackTests = Join-Path $PSScriptRoot '..\maester-pack\configmgr-migration\tests'
    $script:Checks = @(Get-SctCheck)
    $script:Numbers = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\tools\site-check-numbers.json') -Raw | ConvertFrom-Json
    $script:Generator = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\tools\Build-SctMaesterPack.ps1') -Raw
}

Describe 'Imported site assessment tests in the Maester pack (generated)' {
    It 'has one test file and one page for every site check, and no others' {
        $scripts = @(Get-ChildItem -LiteralPath $script:PackTests -Filter 'Test.MP.CMMIG.9*.ps1')
        $pages = @(Get-ChildItem -LiteralPath $script:PackTests -Filter 'Test.MP.CMMIG.9*.md')
        $scripts.Count | Should -Be $script:Checks.Count
        $pages.Count | Should -Be $script:Checks.Count
        foreach ($check in $script:Checks) {
            $number = $script:Numbers.PSObject.Properties[$check.Id]
            $number | Should -Not -BeNullOrEmpty
            Test-Path -LiteralPath (Join-Path $script:PackTests ("Test.MP.CMMIG.{0}.ps1" -f $number.Value)) | Should -Be $true
        }
    }
    It 'gives every check its own number from 9001 up' {
        $values = @($script:Numbers.PSObject.Properties | ForEach-Object { [int]$_.Value })
        @($values | Sort-Object -Unique).Count | Should -Be $values.Count
        @($values | Where-Object { $_ -lt 9001 }).Count | Should -Be 0
    }
    It 'passes each check''s priority to the helper, sets no fixed severity, and tags the check Id' {
        foreach ($check in $script:Checks) {
            $number = $script:Numbers.PSObject.Properties[$check.Id].Value
            $text = Get-Content -LiteralPath (Join-Path $script:PackTests ("Test.MP.CMMIG.{0}.ps1" -f $number)) -Raw
            # Severity is set at run time: Maester lets a severity in the attribute win over the row's, which
            # made Info rows show the check's priority (found by tests/SitePack.OfflineRun.ps1).
            $text | Should -Not -Match "Severity = '"
            $text | Should -Match ([regex]::Escape("Invoke-CmSiteImportedCheck -Id '$($check.Id)' -Priority '$($check.Priority)'"))
            $text | Should -Match ([regex]::Escape("'$($check.Id)'"))
        }
    }
    It 'writes the fix ratings the maintainer set, and only for checks that have them' {
        foreach ($check in $script:Checks) {
            $number = $script:Numbers.PSObject.Properties[$check.Id].Value
            $text = Get-Content -LiteralPath (Join-Path $script:PackTests ("Test.MP.CMMIG.{0}.ps1" -f $number)) -Raw
            $rated = $script:Generator -match ("'" + [regex]::Escape($check.Id) + "' = @\{ UserImpact = '(\w+)'; ImplementationCost = '(\w+)' \}")
            if ($rated) {
                $text | Should -Match ("UserImpact = '{0}'" -f $Matches[1])
                $text | Should -Match ("ImplementationCost = '{0}'" -f $Matches[2])
            }
            else {
                $text | Should -Not -Match 'UserImpact'
            }
        }
        # Recorded 2026-12-08: the maintainer rated 26 checks.
        ([regex]::Matches($script:Generator, "(?m)^\s+'SCT\.[A-Z]+\.\d+' = @\{ UserImpact")).Count | Should -Be 26
    }
}
