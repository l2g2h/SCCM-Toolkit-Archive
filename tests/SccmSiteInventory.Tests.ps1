# Unit tests for the full site documentation (Get-SctSiteInventory, Export-SctSiteInventory).
# Made-up Contoso rows; the module's single reader, Get-SctCimData, is replaced, so no site is touched.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\SccmToolkit\SccmToolkit.psd1') -Force
}

Describe 'Get-SctSiteInventory' {
    BeforeAll {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'FROM SMS_Package') { return @([pscustomobject]@{ Name = 'Zip tool <b>'; Version = '23'; Manufacturer = 'Contoso'; PackageID = 'CON00012'; PkgSourcePath = '\\con-fs\src\zip'; IsPredefinedPackage = $false; LastRefreshTime = [datetime]'2026-01-02'; ExtraList = @(1, 2) }) }
            if ($Query -match 'FROM SMS_Site$') { return @([pscustomobject]@{ SiteCode = 'CON'; SiteName = 'Contoso'; Type = 2; Version = '5.00.9146.1000' }) }
            if ($Query -match 'FROM SMS_Role') { throw 'Invalid class' }
            if ($Query -match 'FROM SMS_Collection') { return @([pscustomobject]@{ Name = 'B'; CollectionID = 'CON00002' }, [pscustomobject]@{ Name = 'A'; CollectionID = 'CON00001' }) }
            return @()
        }
        $script:Inventory = Get-SctSiteInventory -SiteCode CON -SkipApplicationDetail
    }
    It 'returns a listing for every entry of the table except applications when their detail is skipped' {
        $keys = @($script:Inventory.Listings | ForEach-Object { $_.Key })
        $keys | Should -Contain 'packages'
        $keys | Should -Contain 'security-roles'
        $keys | Should -Not -Contain 'applications'
        @($keys | Group-Object | Where-Object { $_.Count -gt 1 }).Count | Should -Be 0
        @($script:Inventory.Listings | ForEach-Object { $_.Group } | Sort-Object -Unique) | Should -Be @('Assign', 'Rebuild', 'Site', 'Updates')
    }
    It 'keeps every property in Data and the page fields in Rows, with dates and lists as text' {
        $packages = $script:Inventory.Listings | Where-Object { $_.Key -eq 'packages' }
        $packages.Status | Should -Be 'Read'
        $packages.Rows[0].Name | Should -Be 'Zip tool <b>'
        $packages.Rows[0].PSObject.Properties.Name | Should -Not -Contain 'ExtraList'
        $packages.Data[0].ExtraList | Should -Be '1; 2'
        $packages.Data[0].LastRefreshTime | Should -Be '2026-01-02T00:00:00'
    }
    It 'says Empty for a listing with no rows and NotRead, with the reason, for a class that cannot be read' {
        ($script:Inventory.Listings | Where-Object { $_.Key -eq 'scripts' }).Status | Should -Be 'Empty'
        $roles = $script:Inventory.Listings | Where-Object { $_.Key -eq 'security-roles' }
        $roles.Status | Should -Be 'NotRead'
        $roles.Note | Should -Match 'Invalid class'
    }
    It 'names a page field the site did not return instead of hiding it' {
        ($script:Inventory.Listings | Where-Object { $_.Key -eq 'sites' }).Note | Should -Match 'no property named: BuildNumber'
    }
    It 'sorts a listing by its sort field and reads only the groups asked for' {
        @(($script:Inventory.Listings | Where-Object { $_.Key -eq 'collections' }).Rows | ForEach-Object { $_.Name }) | Should -Be @('A', 'B')
        @((Get-SctSiteInventory -SiteCode CON -Group Updates).Listings | ForEach-Object { $_.Group } | Sort-Object -Unique) | Should -Be @('Updates')
    }
    It 'sends only SELECT queries' {
        Should -Invoke -ModuleName SccmToolkit Get-SctCimData -ParameterFilter { $Query -notmatch '^SELECT ' } -Times 0
    }
}

Describe 'Export-SctSiteInventory' {
    BeforeAll {
        Mock -ModuleName SccmToolkit Get-SctCimData {
            if ($Query -match 'FROM SMS_Package') { return @([pscustomobject]@{ Name = 'Zip tool <b>'; Version = '23'; Manufacturer = 'Contoso'; PackageID = 'CON00012'; PkgSourcePath = '\\con-fs\src\zip'; IsPredefinedPackage = $false; LastRefreshTime = [datetime]'2026-01-02'; ExtraList = @(1, 2) }) }
            if ($Query -match 'FROM SMS_Role') { throw 'Invalid class' }
            return @()
        }
        $script:Out = Join-Path $TestDrive 'doc'
        $script:Result = Get-SctSiteInventory -SiteCode CON -SkipApplicationDetail | Export-SctSiteInventory -Path $script:Out
    }
    It 'writes the front page, a page per group, the whole inventory and two data files per listing' {
        ($script:Result.Files -join ',') | Should -Be 'index.html,rebuild-in-intune.html,who-gets-what.html,windows-updates.html,the-site.html,site-inventory.json'
        foreach ($file in $script:Result.Files) { Test-Path -LiteralPath (Join-Path $script:Out $file) | Should -Be $true }
        Test-Path -LiteralPath (Join-Path $script:Out 'data\packages.csv') | Should -Be $true
        Test-Path -LiteralPath (Join-Path $script:Out 'data\packages.json') | Should -Be $true
        $script:Result.NotRead | Should -Be 1
    }
    It 'encodes text from the site on the page and keeps every property in the JSON file' {
        (Get-Content -LiteralPath (Join-Path $script:Out 'rebuild-in-intune.html') -Raw) | Should -Match 'Zip tool &lt;b&gt;'
        $data = @(Get-Content -LiteralPath (Join-Path $script:Out 'data\packages.json') -Raw | ConvertFrom-Json)
        @($data | ForEach-Object { $_ })[0].ExtraList | Should -Be '1; 2'
        (Get-Content -LiteralPath (Join-Path $script:Out 'data\packages.csv'))[0] | Should -Match '"Name","Version","Manufacturer"'
    }
    It 'writes a header-only CSV for an empty listing and says so on the page' {
        @(Get-Content -LiteralPath (Join-Path $script:Out 'data\scripts.csv')).Count | Should -Be 1
        (Get-Content -LiteralPath (Join-Path $script:Out 'rebuild-in-intune.html') -Raw) | Should -Match 'None at this site'
        (Get-Content -LiteralPath (Join-Path $script:Out 'index.html') -Raw) | Should -Match 'Could not be read'
    }
}
