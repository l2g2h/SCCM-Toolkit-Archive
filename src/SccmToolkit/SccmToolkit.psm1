# SccmToolkit - read-only assessment checks for a Configuration Manager site.
# MIT License. See LICENSE in the repository root.
# Works in Windows PowerShell 5.1 and PowerShell 7. Reads the SMS Provider over CIM. Changes nothing.
#
# WHAT THIS FILE IS
#   The whole module. One file on purpose, so it can be read top to bottom and copied to a site server.
#   Full documentation is in the docs folder of the repository; start with docs/README.md.
#
# HOW IT IS LAID OUT (top to bottom)
#   1. Tables      $script:SctSupportTable (versions and support dates), $script:SctCheckTable (every check).
#   2. Plumbing    Get-SctCimData (the only function that reads a site), New-SctResult (the result row).
#   3. Helpers     Get-SctSupportTable, Get-SctSiteCode, ConvertFrom-SctCoMgmtWorkloadFlag.
#   4. Checks      One Test-Sct* function per check. Each reads, decides, and returns one result row.
#   5. Runner      Invoke-SctAssessment (runs the check table), Get-SctCheck (lists it).
#   6. Output      Export-SctResult, Import-SctResult, Compare-SctResult, Export-SctHtmlReport.
#   7. Exports     Export-ModuleMember at the bottom. A new public function must be added there AND to
#                  FunctionsToExport in SccmToolkit.psd1.
#
# RULES FOR ANYONE CHANGING THIS FILE (the reasons are in docs/04-maintaining.md)
#   - Read-only. Checks send SELECT queries through Get-SctCimData and nothing else. No Set-, Invoke-CimMethod,
#     Remove- or registry writes. Scripts that change things belong in a separate place, not in this module.
#   - Must run in Windows PowerShell 5.1: no ternary operator, no ??, no ?., no && or ||, no -Parallel,
#     no Get-WmiObject (gone in 7). Keep the file plain ASCII; 5.1 misreads UTF-8 without a byte order mark.
#   - Wrap anything that may be one item or none in @( ) before using .Count. Strict mode is on, and in 5.1 a
#     single object has no Count.
#   - No customer, person, tenant, server or domain names anywhere, including comments and tests. Examples
#     use Contoso.
#   - Do not paste code from other projects unless their licence allows it and the notice is kept. Most checks
#     here re-implement an idea in new code; see docs/06-sources-and-licences.md.
#   - A check that reads something Microsoft does not document is marked DataSource = 'Undocumented' in the
#     check table and says NOT VERIFIED in its help until someone has compared it with a live site.

# Strict mode makes a mistyped variable or property an error instead of a silent empty value.
Set-StrictMode -Version 2.0

# Source: https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions
# Read 2026-12-04. Add a row when Microsoft publishes a new version.
$script:SctSupportTable = @(
    [pscustomobject]@{ Build = 9152; Version = '2609'; SupportEnd = [datetime]'2028-03-28' }
    [pscustomobject]@{ Build = 9146; Version = '2603'; SupportEnd = [datetime]'2027-11-05' }
    [pscustomobject]@{ Build = 9141; Version = '2509'; SupportEnd = [datetime]'2027-05-12' }
    [pscustomobject]@{ Build = 9135; Version = '2503'; SupportEnd = [datetime]'2026-09-30' }
    [pscustomobject]@{ Build = 9132; Version = '2409'; SupportEnd = [datetime]'2026-06-04' }
    [pscustomobject]@{ Build = 9128; Version = '2403'; SupportEnd = [datetime]'2025-10-22' }
    [pscustomobject]@{ Build = 9122; Version = '2309'; SupportEnd = [datetime]'2025-04-09' }
    [pscustomobject]@{ Build = 9106; Version = '2303'; SupportEnd = [datetime]'2024-10-10' }
    [pscustomobject]@{ Build = 9096; Version = '2211'; SupportEnd = [datetime]'2024-06-05' }
    [pscustomobject]@{ Build = 9088; Version = '2207'; SupportEnd = [datetime]'2024-02-12' }
)

# Every check, in run order. This table is the single list of what exists: Invoke-SctAssessment runs it,
# Get-SctCheck returns it, and New-SctResult looks Priority and DataSource up in it by Id.
# To add a check: write the Test-Sct* function, add ONE row here, export the function (bottom of this file
# and the .psd1), add unit tests, add a line to docs/03-checks.md and CHANGELOG.md.
# Id format: SCT.<AREA>.<nnn>. Numbers follow the project's check list, so gaps are normal (001, 002, 005).
# Never reuse or renumber an Id: saved runs are compared by Id.
# Priority follows the project's check list:
# High = Microsoft documents it as blocking a cutover, or it is a known attack path; Medium = needs a
# replacement or cleanup decision; Low = context. DataSource says whether Microsoft documents what the check
# reads. 'Undocumented' checks need confirming against a live site.
$script:SctCheckTable = @(
    [pscustomobject]@{ Id = 'SCT.SITE.001'; Command = 'Test-SctSiteVersion'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SITE.002'; Command = 'Test-SctSiteBackupTask'; Priority = 'High'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.COMGMT.001'; Command = 'Test-SctCoManagement'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.COMGMT.002'; Command = 'Test-SctCoMgmtWorkload'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.COMGMT.005'; Command = 'Test-SctCoManagedDevice'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.JOIN.001'; Command = 'Test-SctDeviceJoinState'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.CLOUD.001'; Command = 'Test-SctCloudManagementGateway'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.CLIENT.001'; Command = 'Test-SctClientPush'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.CLIENT.003'; Command = 'Test-SctClientPushAccount'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.ACCT.001'; Command = 'Test-SctNetworkAccessAccount'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.DISC.001'; Command = 'Test-SctDiscoveryMethod'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.CLIENT.002'; Command = 'Test-SctInactiveClient'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.CLIENT.006'; Command = 'Test-SctClientOperatingSystem'; Priority = 'High'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SUP.001'; Command = 'Test-SctSoftwareUpdatePoint'; Priority = 'High'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.001'; Command = 'Test-SctApplication'; Priority = 'High'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.003'; Command = 'Test-SctTaskSequence'; Priority = 'High'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.OPS.001'; Command = 'Test-SctComponentStatus'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.OPS.002'; Command = 'Test-SctSiteSystemStatus'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.OPS.003'; Command = 'Test-SctUpdateSync'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.OPS.004'; Command = 'Test-SctBoundaryWithoutGroup'; Priority = 'Low'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SEC.001'; Command = 'Test-SctPxePassword'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.SEC.002'; Command = 'Test-SctBootImageCommandSupport'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SEC.003'; Command = 'Test-SctAdministrator'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SEC.004'; Command = 'Test-SctForest'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.BG.001'; Command = 'Test-SctBoundaryGroup'; Priority = 'Low'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.COLL.001'; Command = 'Test-SctIncrementalCollection'; Priority = 'Low'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.COLL.002'; Command = 'Test-SctCollectionVariable'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SUP.002'; Command = 'Test-SctAutoDeploymentRule'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.010'; Command = 'Test-SctPackage'; Priority = 'High'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.012'; Command = 'Test-SctDeployment'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.OPS.005'; Command = 'Test-SctContentDistribution'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SRV.001'; Command = 'Test-SctSiteServerDisk'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SRV.002'; Command = 'Test-SctSiteServerAdministrator'; Priority = 'Medium'; DataSource = 'Documented' }
    # Added in 0.12.0, written from the names a live 2603 site showed (tools/Export-SctSiteSnapshot.ps1).
    [pscustomobject]@{ Id = 'SCT.CLOUD.004'; Command = 'Test-SctClientCommunication'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.CLIENT.004'; Command = 'Test-SctUpdateBasedClientInstall'; Priority = 'High'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.ACCT.002'; Command = 'Test-SctDiscoveryAccount'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.SUP.003'; Command = 'Test-SctUpdatePointConnection'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.JOIN.002'; Command = 'Test-SctCloudClientSetting'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.SITE.003'; Command = 'Test-SctMaintenanceTask'; Priority = 'Low'; DataSource = 'Documented' }
    # Ids below follow the check list agreed with the maintainer (the Sheet's "Check list" tab).
    [pscustomobject]@{ Id = 'SCT.CLIENT.005'; Command = 'Test-SctActiveDirectoryPublishing'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.CLIENT.007'; Command = 'Test-SctClientVersion'; Priority = 'Low'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.INV.001'; Command = 'Test-SctHierarchy'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.INV.002'; Command = 'Test-SctSiteSystemRole'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.INV.005'; Command = 'Test-SctProviderAndDatabase'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.REPL.007'; Command = 'Test-SctCollection'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.008'; Command = 'Test-SctClientSetting'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.004'; Command = 'Test-SctConfigurationBaseline'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.011'; Command = 'Test-SctOsDeploymentContent'; Priority = 'Low'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.CLOUD.003'; Command = 'Test-SctEntraConnection'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.INV.003'; Command = 'Test-SctDistributionPoint'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.006'; Command = 'Test-SctThirdPartyUpdateCatalog'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.REPL.009'; Command = 'Test-SctAntimalwarePolicy'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.REPL.013'; Command = 'Test-SctRunScript'; Priority = 'Medium'; DataSource = 'Documented' }
    [pscustomobject]@{ Id = 'SCT.SEC.005'; Command = 'Test-SctSigningAndEncryption'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.SUP.004'; Command = 'Test-SctUpdateClientSetting'; Priority = 'Medium'; DataSource = 'Undocumented' }
    [pscustomobject]@{ Id = 'SCT.INV.007'; Command = 'Test-SctReportingPoint'; Priority = 'Low'; DataSource = 'Documented' }
)

# Checks that have been compared with the console on a live site, and the Configuration Manager version of
# that site. "Verified" is a different thing from DataSource: DataSource says whether Microsoft documents what
# a check reads; Verified says someone has seen the check give the right answer on a real site.
# A check goes in here only after its result was compared with the Configuration Manager console on a live
# site and matched. Running without an error is not enough.
# To mark a check verified, add a line such as:   'SCT.SITE.001' = '2509'
# and remove its line from docs/07-status-and-roadmap.md in the same pull request.
$script:SctVerifiedTable = @{
    # 2026-12-07, lab site on 2603: Monitoring > Component Status showed the same one critical and eight
    # warning components the check named.
    'SCT.OPS.001' = '2603'
    # 2026-12-07, lab site on 2603: site Properties > Communication Security showed "HTTPS or EHTTP",
    # revocation list check ticked, PKI client certificate not ticked: what the check read from the value 1248.
    'SCT.CLOUD.004' = '2603'
    # 2026-12-07, lab site on 2603: Client Push Installation Properties showed automatic push ticked and
    # NTLM fallback not ticked (the check had the second one backwards until this comparison), and the one
    # push account the check listed.
    'SCT.CLIENT.001' = '2603'
    'SCT.CLIENT.003' = '2603'
    # 2026-12-07, lab site on 2603: Software Update-Based Client Installation Properties showed the box
    # unticked, as the check reported. Only the "off" state has been seen.
    'SCT.CLIENT.004' = '2603'
}

# Which site checks are shown beside which Microsoft 365 pack tests in the combined report
# (Export-SctCombinedReport). One row per migration topic that both sides look at. To add a pair, add a row;
# an Id that is not in a run is shown as "not in this run".
$script:SctPairTable = @(
    [pscustomobject]@{ Topic = 'Co-management workloads'; SiteIds = @('SCT.COMGMT.002'); PackIds = @('MP.CMMIG.2002') }
    [pscustomobject]@{ Topic = 'Devices enrolled in Intune'; SiteIds = @('SCT.COMGMT.005'); PackIds = @('MP.CMMIG.2001') }
    [pscustomobject]@{ Topic = 'Device join state'; SiteIds = @('SCT.JOIN.001'); PackIds = @('MP.CMMIG.3001', 'MP.CMMIG.3005') }
    [pscustomobject]@{ Topic = 'Inactive and stale devices'; SiteIds = @('SCT.CLIENT.002'); PackIds = @('MP.CMMIG.2003') }
    [pscustomobject]@{ Topic = 'Applications and packages'; SiteIds = @('SCT.REPL.001', 'SCT.REPL.010'); PackIds = @('MP.CMMIG.4006') }
    [pscustomobject]@{ Topic = 'Software updates'; SiteIds = @('SCT.SUP.001', 'SCT.SUP.002'); PackIds = @('MP.CMMIG.4004') }
    [pscustomobject]@{ Topic = 'Operating system deployment'; SiteIds = @('SCT.REPL.003'); PackIds = @('MP.CMMIG.4010', 'MP.CMMIG.1005') }
    [pscustomobject]@{ Topic = 'Antivirus policies'; SiteIds = @('SCT.REPL.009'); PackIds = @('MP.CMMIG.4012') }
    [pscustomobject]@{ Topic = 'Scripts'; SiteIds = @('SCT.REPL.013'); PackIds = @('MP.CMMIG.4013') }
    [pscustomobject]@{ Topic = 'Configuration baselines and Group Policy'; SiteIds = @('SCT.REPL.004'); PackIds = @('MP.CMMIG.4003', 'MP.CMMIG.4015') }
)

# What to do about a finding, per check. Shown beside "what was found" in the Word document and as the
# "Remediation action" of the matching Maester test. Only checks that can end in Fail or Warning have an entry.
# Drafted 2026-12-09 from the Microsoft pages each check already cites, then REVIEWED AND SET BY THE MAINTAINER,
# one check at a time, on 2026-12-09 (all 26). They are written for a site that is being migrated
# or retired: fix what the move depends on, do not repair what is about to be removed. Change a text only on the
# maintainer's word. Each is advice to weigh, not an instruction: none of these is run by the
# toolkit. Keep each to a few sentences, say where in the console, and end with the Microsoft link.
$script:SctWhatToDoTable = @{
    'SCT.ACCT.001'   = 'Turn on Enhanced HTTP (or HTTPS) and remove the network access account: Administration > Site Configuration > Sites > Configure Site Components > Software Distribution > Network access account. Every client can read the password of this account, so it is a known way to steal a domain credential. After removing it, disable the account or change its password, because clients keep a copy of the old one. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts#network-access-account'
    'SCT.ACCT.002'   = 'Record each named discovery account and confirm it has read access to its search location only: Administration > Hierarchy Configuration > Discovery Methods. A named account is normal where the site reads another forest. When devices leave Active Directory, turn the discovery method off altogether; the account is then no longer needed and can be disabled. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts'
    'SCT.BG.001'     = 'For a site that is being migrated or retired, leave empty boundary groups alone and fix only a group whose clients cannot get content: Administration > Hierarchy Configuration > Boundary Groups, columns Member Count and Site System Count. A group with boundaries and no site systems leaves its clients without a content source unless a neighbour or the default site boundary group covers them. Before deleting any group, check that no deployment or site assignment depends on it. See https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups'
    'SCT.CLIENT.001' = 'First, turn off the fallback to NTLM now, whatever is decided about client push: Administration > Site Configuration > Sites > Client Installation Settings > Client Push Installation, General tab. Then turn automatic client push off: it installs the client again on devices that are being moved to Intune. A device that still needs the client should get it from Intune instead (a co-management settings policy for Autopilot devices, or ccmsetup.msi deployed as an Intune app). See https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation'
    'SCT.CLIENT.002' = 'Remove the records of devices that no longer exist: Monitoring > Client Status, sorted by last activity, or let the maintenance task Delete Inactive Client Discovery Data do it. Do not spend time repairing the client on a device that is going to Intune; enrol that device instead. Use what is left as the count of real devices to move. See https://learn.microsoft.com/intune/configmgr/core/clients/manage/monitor-clients'
    'SCT.CLIENT.003' = 'Once automatic client push is off (see the client push finding), remove every client push account from the site, then disable those accounts in Active Directory: Client Push Installation > Accounts tab. Each one is a local administrator on the computers it installs to and its password has been stored on the site for years. If an account must stay for now, change its password, make sure it is not a domain administrator and deny it interactive sign-in. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts'
    'SCT.CLIENT.004' = 'Turn software update-based client installation off when devices are meant to move to Intune, otherwise a device that scans the software update point gets the client again: Administration > Site Configuration > Sites > Client Installation Settings > Software Update-Based Client Installation. A device that still needs the client can get it from Intune instead (a co-management settings policy for Autopilot devices, or ccmsetup.msi deployed as an Intune app). See https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#BKMK_DeployClientSUP'
    'SCT.CLIENT.005' = 'While the site publishes to Active Directory, domain-joined devices find it there and client setup reads its installation properties from there. Before devices leave the domain, give them another way to find the site (a cloud management gateway, or properties on the ccmsetup command line). When the site is retired, stop publishing (Sites > Properties > Publishing) and remove its entries from the System Management container. Deleting those entries needs an Active Directory administrator, so book that step in the retirement plan. See https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties-published-to-active-directory-domain-services'
    'SCT.CLOUD.004'  = 'Turn on Enhanced HTTP now: Administration > Site Configuration > Sites > Properties > Communication Security, option "Use Configuration Manager-generated certificates for HTTP site systems". It is one setting, needs no certificates of your own, and is also what lets the network access account go. Check first that no client or site system is on a version too old for it. Where the organisation has a PKI, plan the move of the site systems to HTTPS as well. Microsoft has deprecated plain HTTP client communication, and co-management through a cloud management gateway needs one of the two. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http'
    'SCT.COLL.001'   = 'For a site that is being migrated, act only if collection evaluation is visibly slow, for example when the co-management pilot collections take hours to fill. Then turn off "Use incremental updates for this collection" on collections that do not need a member within minutes, largest first and those built on other incremental collections first: collection > Properties > Membership Rules. Keep incremental updates on the co-management pilot and workload collections, which do need members quickly. Microsoft recommends keeping the total under about 200. See https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/best-practices-for-collections#limit-incremental-updates'
    'SCT.COMGMT.001' = 'Decide first which path the project takes: co-management (devices keep the client for a while and workloads move to Intune one by one) or straight to Intune (each device is reset or enrolled again, and this finding is then expected). For co-management, enable it at Administration > Cloud Services > Cloud Attach > Configure Cloud Attach, with automatic enrollment set to a pilot collection first; it needs Microsoft Entra hybrid joined or joined devices, Intune licences and the MDM authority set to Intune. The Intune side of those prerequisites is tested by the Maester pack of this toolkit (tests MP.CMMIG.1001 to 1005). See https://learn.microsoft.com/intune/configmgr/comanage/how-to-enable'
    'SCT.COMGMT.005' = 'Compare the number of clients the site reports as enrolled with what Intune holds. The usual causes for a client that is not enrolled are a device that is not hybrid joined or joined, a user without an Intune licence, or an enrollment restriction. To find which, run the device module of this toolkit on a sample of those devices (its join state and enrollment checks name the cause), or read CoManagementHandler.log on the device. See https://learn.microsoft.com/intune/configmgr/comanage/how-to-monitor'
    'SCT.DISC.001'   = 'Turn Heartbeat Discovery on (the default is every 7 days) and keep its schedule shorter than the Delete Aged Discovery Data task: Administration > Hierarchy Configuration > Discovery Methods > Heartbeat Discovery. Without it client records are not kept alive, so the inactive-client count in this report cannot be trusted; fix this before sizing the migration. If the site will be switched off within a few weeks, it can be left as it is, with a note that client records may be stale. See https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/run-discovery'
    'SCT.OPS.001'    = 'For a site that is being migrated, fix only the components the migration depends on (management point, policy, collection evaluation, cloud attach, discovery); record the rest and leave them. For each of those, open its messages in Monitoring > System Status > Component Status (right-click > Show Messages > All) and read the matching log on the site server. See https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system'
    'SCT.OPS.002'    = 'For a site that is being migrated, fix the roles devices still need during the move (management point, distribution points that hold needed content, cloud management gateway, service connection point); record the rest and leave them. Open the messages of each such role in Monitoring > System Status > Site Status. Remove roles from servers that have been retired: every role removed now is one less to uninstall when the site itself is retired (Administration > Site Configuration > Servers and Site System Roles). See https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system'
    'SCT.OPS.003'    = 'Decide first whether Windows updates stay with the site. If they move to Intune update rings or Windows Autopatch, do not repair this software update point; plan its removal. If they stay, open Monitoring > Software Update Point Synchronization Status and read wsyncmgr.log and WCM.log on the site server; common causes are a stopped WSUS service, a proxy change, or a WSUS database in need of maintenance. Either way treat it as urgent: until it is fixed or the workload has moved, devices get no new updates from the site. See https://learn.microsoft.com/intune/configmgr/sum/get-started/synchronize-software-updates'
    'SCT.OPS.004'    = 'For a site that is being migrated, act only if devices in those networks cannot get content or cannot be assigned to the site; otherwise leave these boundaries, they go away with the site. For a site that stays, add each one to a boundary group or delete it: a boundary in no boundary group does nothing (Administration > Hierarchy Configuration > Boundaries, Group Count column). See https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups'
    'SCT.OPS.005'    = 'First decide which content is still needed during the move (the client package, task sequence content, applications not yet in Intune). Repair only that: in Monitoring > Distribution Status > Content Status, redistribute what failed or is still in progress, and read distmgr.log on the site server for the reason. Remove the rest from the distribution points instead of repairing it. See https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/monitor-content-you-have-distributed'
    'SCT.SEC.001'    = 'Set a PXE password on every PXE-enabled distribution point, and make it a long one, because a short password can be guessed offline from a captured boot file: Administration > Distribution Points > Properties > PXE tab, "Require a password when computers use PXE". Without one, anyone on the network who can start a PXE boot can read the boot media and what it carries. Where new devices are provisioned with Windows Autopilot, turn PXE off on the distribution points altogether; off is safer than any password. See https://learn.microsoft.com/intune/configmgr/osd/deploy-use/use-pxe-to-deploy-windows-over-the-network'
    'SCT.SEC.002'    = 'Command support (F8) in a boot image gives a system command prompt to whoever sits at the device during a task sequence. If imaging is being replaced by Windows Autopilot, this goes away with the boot images; fix it only if task sequences will still run for months. In that case turn it off on boot images used in production and keep it only on a separate image for troubleshooting: Software Library > Operating Systems > Boot Images > Properties > Customization, "Enable command support (testing only)", then update the distribution points. See https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images'
    'SCT.SEC.005'    = 'Turn on all three site options now: Administration > Site Configuration > Sites > Properties > Signing and Encryption ("Require signing", "Require SHA-256", "Use encryption"). Every supported client handles them. Do not hold the site back for an old client that cannot: move that device to Intune instead, as a co-managed device whose client is delivered by Intune, which is also less work to keep running. See https://learn.microsoft.com/intune/configmgr/core/plan-design/security/plan-for-security#signing-and-encryption'
    'SCT.SITE.001'   = 'Compare the date support ends with the date the migration is planned to finish. The migration itself depends on a supported version: cloud attach and co-management can stop working with the service on a site that is out of support, and such a site gets no fixes. If support ends before the last device has moved, update the site first, through Administration > Updates and Servicing, running the prerequisite check before the update. Each version is supported for 18 months. If the site is retired inside the support window, record that as the decision. See https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions'
    'SCT.SITE.002'   = 'Make sure the site can be recovered: either enable the Backup Site Server maintenance task (Administration > Site Configuration > Sites > Site Maintenance) or confirm that a SQL Server backup of the site database is taken and tested, which Microsoft supports as the alternative. Confirm a good backup exists before the first migration change (enabling cloud attach, a site update, removing roles). Keep a final backup after the site is switched off, for audit and for questions about what was deployed. See https://learn.microsoft.com/intune/configmgr/core/servers/manage/backup-and-recovery'
    'SCT.SRV.001'    = 'Do this before anything else in the project: a full disk stops the site, and with it policy and content for every device. For a site that is being migrated the cheapest fix is to remove content that will not move to Intune (see the content distribution finding) and to move backups and old logs off the drive. Extend the volume, or move the content library to another drive, only if a site update is still planned: site updates expand their files on the site server and fail part-way without room. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/the-content-library'
    'SCT.SRV.002'    = 'Remove every member of the local Administrators group of the site server that is not needed today: Computer Management > Local Users and Groups > Groups > Administrators. The site server can install software on every device it manages, so its administrators are as powerful as domain administrators. Replace personal accounts with a group. The migration will add people to this group (consultants, project accounts): note who, and remove them when the project ends. See https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/security-and-privacy-for-site-administration'
    'SCT.SUP.003'    = 'Decide first whether Windows updates are moving to Intune update rings or Windows Autopatch soon. If they are, move that workload first and retire this software update point instead of securing it. If they are not moving soon, secure it with SSL: put a server certificate on the WSUS site in IIS, require SSL on its virtual directories, run "wsusutil configuressl", then tick "Require SSL communication to the WSUS server" on the software update point (Administration > Site Configuration > Servers and Site System Roles > Software update point > Properties). Until one of the two is done, a device on the same network can be fed false update data, so do not let it wait for the end of the project. See https://learn.microsoft.com/intune/configmgr/sum/get-started/software-update-point-ssl'
}

# Where to look in the Configuration Manager console to compare each check's finding (used by Get-SctCheck
# and Export-SctVerificationSheet). Paths are from general knowledge of the product and can differ slightly by
# version; correct a path here when a site shows otherwise. A check with no row is shown as "(no path recorded)".
$script:SctConsoleTable = @{
    'SCT.SITE.001' = 'Administration > Site Configuration > Sites (version, build)'
    'SCT.SITE.002' = 'Administration > Sites > Site Maintenance > Backup Site Server'
    'SCT.COMGMT.001' = 'Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads)'
    'SCT.COMGMT.002' = 'Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads)'
    'SCT.COMGMT.005' = 'Administration > Cloud Services > Cloud Attach (properties: Enablement, Workloads)'
    'SCT.JOIN.001' = 'Monitoring > Co-management (dashboard); Assets and Compliance > Devices (add the columns for Microsoft Entra join type)'
    'SCT.CLOUD.001' = 'Administration > Cloud Services > Cloud Management Gateway'
    'SCT.CLIENT.001' = 'Administration > Sites > Client Installation Settings > Client Push Installation (General and Accounts tabs)'
    'SCT.CLIENT.003' = 'Administration > Sites > Client Installation Settings > Client Push Installation (General and Accounts tabs)'
    'SCT.ACCT.001' = 'Administration > Sites > Configure Site Components > Software Distribution > Network access account'
    'SCT.DISC.001' = 'Administration > Hierarchy Configuration > Discovery Methods'
    'SCT.CLIENT.002' = 'Monitoring > Client Status'
    'SCT.CLIENT.006' = 'Assets and Compliance > Devices (Operating System column), or the built-in collections for servers and workstations'
    'SCT.SUP.001' = 'Administration > Servers and Site System Roles; Monitoring > Software Update Point Synchronization Status'
    'SCT.REPL.001' = 'Software Library > Applications; Operating Systems > Task Sequences'
    'SCT.REPL.003' = 'Software Library > Applications; Operating Systems > Task Sequences'
    'SCT.OPS.001' = 'Monitoring > System Status > Component Status, Site Status'
    'SCT.OPS.002' = 'Monitoring > System Status > Component Status, Site Status'
    'SCT.OPS.003' = 'Administration > Servers and Site System Roles; Monitoring > Software Update Point Synchronization Status'
    'SCT.OPS.004' = 'Administration > Hierarchy Configuration > Boundaries (Group Count column)'
    'SCT.SEC.001' = 'Administration > Distribution Points > properties > PXE tab'
    'SCT.SEC.002' = 'Software Library > Operating Systems > Boot Images > properties > Customization'
    'SCT.SEC.003' = 'Administration > Security > Administrative Users'
    'SCT.SEC.004' = 'Administration > Hierarchy Configuration > Active Directory Forests'
    'SCT.BG.001' = 'Administration > Hierarchy Configuration > Boundary Groups (Member Count and Site System Count columns)'
    'SCT.COLL.001' = 'Assets and Compliance > Device Collections and User Collections > each collection > Properties > Membership Rules (Use incremental updates)'
    'SCT.COLL.002' = 'Assets and Compliance > Device Collections > each collection > Properties > Collection Variables'
    'SCT.SUP.002' = 'Software Library > Software Updates > Automatic Deployment Rules'
    'SCT.REPL.010' = 'Software Library > Application Management > Packages'
    'SCT.REPL.012' = 'Monitoring > Deployments'
    'SCT.REPL.013' = 'Software Library > Scripts'
    'SCT.OPS.005' = 'Monitoring > Distribution Status > Distribution Point Group Status'
    'SCT.SRV.001' = 'On the site server: File Explorer > This PC, or Disk Management'
    'SCT.SRV.002' = 'On the site server: Computer Management > Local Users and Groups > Groups > Administrators'
    'SCT.CLOUD.004' = 'Administration > Site Configuration > Sites > Properties > Communication Security'
    'SCT.CLIENT.004' = 'Administration > Site Configuration > Sites > Client Installation Settings > Software Update-Based Client Installation'
    'SCT.ACCT.002' = 'Administration > Hierarchy Configuration > Discovery Methods > each Active Directory method > the account on its search location'
    'SCT.SUP.003' = 'Administration > Site Configuration > Servers and Site System Roles > Software update point > Properties'
    'SCT.JOIN.002' = 'Administration > Client Settings > Default Client Settings > Cloud Services'
    'SCT.SITE.003' = 'Administration > Site Configuration > Sites > Site Maintenance'
    'SCT.CLIENT.005' = 'Administration > Site Configuration > Sites > Properties > Publishing; Client Installation Settings > Client Push Installation > Installation Properties'
    'SCT.CLIENT.007' = 'Assets and Compliance > Devices (Client Version column); Monitoring > Client Status'
    'SCT.INV.001' = 'Administration > Site Configuration > Sites'
    'SCT.INV.002' = 'Administration > Site Configuration > Servers and Site System Roles; Administration > Distribution Points'
    'SCT.INV.005' = 'Administration > Site Configuration > Servers and Site System Roles; Administration > Distribution Points'
    'SCT.REPL.007' = 'Assets and Compliance > Device Collections, User Collections (Maintenance Windows column)'
    'SCT.REPL.008' = 'Administration > Client Settings; Assets and Compliance > Endpoint Protection > Antimalware Policies'
    'SCT.REPL.004' = 'Assets and Compliance > Compliance Settings > Configuration Baselines (Deployed column)'
    'SCT.REPL.011' = 'Software Library > Operating Systems > Boot Images, Operating System Images, Operating System Upgrade Packages, Driver Packages'
    'SCT.CLOUD.003' = 'Administration > Cloud Services > Azure Services, Microsoft Entra Tenants'
    'SCT.INV.003' = 'Administration > Site Configuration > Servers and Site System Roles; Administration > Distribution Points'
    'SCT.REPL.006' = 'Software Library > Software Updates > Third-Party Software Update Catalogs; the software update point component properties'
    'SCT.REPL.009' = 'Administration > Client Settings; Assets and Compliance > Endpoint Protection > Antimalware Policies'
    'SCT.SEC.005' = 'Administration > Site Configuration > Sites > Properties > Signing and Encryption; Sites > Hierarchy Settings > Client Approval and Conflicting Records'
    'SCT.SUP.004' = 'Administration > Client Settings > Default Client Settings > Software Updates'
    'SCT.INV.007' = 'Administration > Site Configuration > Servers and Site System Roles (Reporting services point); Monitoring > Reporting'
}

# What each check needs beyond reading the SMS Provider. A check that is not listed needs only the provider.
#   ServerWmi = read access to Windows management data (namespace root\cimv2) on the site server. Run on the
#               server itself, any account can read it; from another machine it needs local administrator
#               rights on the server (that is how Windows guards remote WMI).
# Invoke-SctAssessment tests each kind of access ONCE, warns which checks cannot run, and carries on.
# Since 0.14.0 such a check is Investigate (could not run), the same word the Maester pack uses for it.
# "Skipped" is kept for "nothing to judge". Name and Area are repeated here so that the row carries the
# check's real name without running it.
$script:SctRequiresTable = @{
    'SCT.SRV.001' = @{ Access = 'ServerWmi'; Name = 'Site server disks have free space'; Area = 'Site server' }
    'SCT.SRV.002' = @{ Access = 'ServerWmi'; Name = 'Local administrators of the site server'; Area = 'Site server' }
}

function Get-SctCimData {
    <#
    .SYNOPSIS
    The single place where the module reads from a site. Unit tests replace this function.
    .DESCRIPTION
    Every check gets its data through this function and nowhere else. That is what keeps the module read-only
    (it only ever calls Get-CimInstance with a SELECT query) and what makes the checks testable without a site:
    the unit tests mock this one function and hand back made-up rows.

    Internal: not exported. When you write a new check, call this; never call Get-CimInstance or Get-WmiObject
    directly. Get-WmiObject does not exist in PowerShell 7.
    .PARAMETER Query
    A WQL SELECT statement.
    .PARAMETER SiteCode
    Site code. Used to build the namespace root\sms\site_<code> when -Namespace is not given.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. localhost, "." and this computer's own name are read locally, without WinRM.
    .PARAMETER Namespace
    Full WMI namespace. Only needed outside the site namespace (Get-SctSiteCode reads root\sms).
    .PARAMETER CimSession
    An existing CIM session. When given, it wins over -SiteServer.
    .NOTES
    Errors are not caught here (ErrorAction Stop). Invoke-SctAssessment catches them and turns them into an Investigate row.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $Query,
        [string] $SiteCode,
        [string] $SiteServer = 'localhost',
        [string] $Namespace,
        $CimSession
    )
    # Site data lives in root\sms\site_<code>. Only the provider lookup reads another namespace.
    if (-not $Namespace) {
        if (-not $SiteCode) { throw 'SiteCode is required when no Namespace is given.' }
        $Namespace = 'root\sms\site_{0}' -f $SiteCode
    }
    $cimParams = @{ Namespace = $Namespace; Query = $Query; ErrorAction = 'Stop' }
    if ($CimSession) {
        $cimParams['CimSession'] = $CimSession
    }
    # A local read needs no WinRM. Passing -ComputerName, even with this computer's own name, would.
    elseif ($SiteServer -and $SiteServer -notin @('localhost', '.', $env:COMPUTERNAME)) {
        $cimParams['ComputerName'] = $SiteServer
    }
    Get-CimInstance @cimParams
}

function New-SctResult {
    <#
    .SYNOPSIS
    Builds the standard result row that every check returns.
    .DESCRIPTION
    One row per check, always with the same properties, so results can be saved, compared and reported without
    knowing which check made them. Priority and DataSource are not passed in: they are looked up by Id in
    $script:SctCheckTable, so they are set in exactly one place.

    Verified and VerifiedOn come from $script:SctVerifiedTable the same way.

    Status words: Pass = looked and found nothing to do. Warning = needs a decision or cleanup. Fail = broken or
    out of support now. Info = a count or a fact, no judgement. Investigate = the check could not read what it
    needs, or something went wrong in it: it says nothing about the site yet, so a person has to look.
    A check the account lacks the access for is Investigate too (since 0.14.0); its summary starts "Could not run:".
    Skipped = there is nothing to judge. No site check returns it today; the word is kept for that meaning.

    Internal: not exported.
    .PARAMETER Id
    Check Id, SCT.<AREA>.<nnn>. Must match a row in $script:SctCheckTable.
    .PARAMETER Name
    Short name, worded as the good state ("Automatic client push is off").
    .PARAMETER Area
    Heading the check is grouped under in reports.
    .PARAMETER Status
    Pass, Warning, Fail, Info, Investigate or Skipped.
    .PARAMETER Summary
    One or two plain sentences: what was found and why it matters.
    .PARAMETER SiteCode
    Site the row is about.
    .PARAMETER Source
    Microsoft Learn page that backs the check.
    .PARAMETER Data
    The numbers or names behind the summary, as an object. Saved with the row.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $Id,
        [Parameter(Mandatory = $true)][string] $Name,
        [Parameter(Mandatory = $true)][string] $Area,
        [Parameter(Mandatory = $true)][ValidateSet('Pass', 'Warning', 'Fail', 'Info', 'Investigate', 'Skipped')][string] $Status,
        [Parameter(Mandatory = $true)][string] $Summary,
        [string] $SiteCode,
        [string] $Source,
        $Data
    )
    # Priority and DataSource come from the check table, not from the caller, so they cannot drift apart.
    $meta = $script:SctCheckTable | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
    $priority = $null; $dataSource = $null
    if ($meta) { $priority = $meta.Priority; $dataSource = $meta.DataSource }
    $verifiedOn = $null
    if ($script:SctVerifiedTable.ContainsKey($Id)) { $verifiedOn = [string]$script:SctVerifiedTable[$Id] }
    [pscustomobject]@{
        PSTypeName = 'SccmToolkit.Result'   # type name, so a format file can be added later
        Id         = $Id
        Name       = $Name
        Area       = $Area
        Priority   = $priority
        Status     = $Status
        Summary    = $Summary
        SiteCode   = $SiteCode
        Source     = $Source
        DataSource = $dataSource
        Verified   = [bool]$verifiedOn      # has this check been confirmed on a live site?
        VerifiedOn = $verifiedOn            # the Configuration Manager version it was confirmed on, or nothing
        Data       = $Data
        CheckedAt  = (Get-Date)
    }
}

function Get-SctSupportTable {
    <#
    .SYNOPSIS
    Returns the Configuration Manager version and support end date table the module uses.
    .DESCRIPTION
    The table is a hand-kept copy of Microsoft's list (build number, version name, support end date). It is the
    one part of the module that goes stale by itself: add a row at the top of $script:SctSupportTable each time
    Microsoft releases a version. See docs/04-maintaining.md.
    .EXAMPLE
    Get-SctSupportTable | Format-Table
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions
    #>
    [CmdletBinding()]
    param()
    $script:SctSupportTable
}

function Get-SctSiteCode {
    <#
    .SYNOPSIS
    Finds the site code served by the SMS Provider on a server.
    .DESCRIPTION
    Reads SMS_ProviderLocation in root\sms and returns the site code of the provider for the local site, or the
    first one listed. Throws when the server has no SMS Provider.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Get-SctSiteCode -SiteServer cm01.contoso.com
    #>
    [CmdletBinding()]
    param(
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $rows = @(Get-SctCimData -Namespace 'root\sms' -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT SiteCode, ProviderForLocalSite FROM SMS_ProviderLocation')
    # A server can list providers for several sites; prefer the one for its own site.
    $local = @($rows | Where-Object { $_.ProviderForLocalSite })
    if ($local.Count -gt 0) { return [string]$local[0].SiteCode }
    if ($rows.Count -gt 0) { return [string]$rows[0].SiteCode }
    throw "No SMS Provider found on '$SiteServer'."
}

function ConvertFrom-SctCoMgmtWorkloadFlag {
    <#
    .SYNOPSIS
    Turns a co-management workload number into the list of workloads it stands for.
    .DESCRIPTION
    Co-management stores the switched workloads as one number, each workload being one bit:
    2 compliance policies, 4 resource access policies, 8 device configuration, 16 Windows Update policies,
    32 Endpoint Protection, 64 client apps, 128 Office Click-to-Run apps. 254 means all seven.
    Returns an array of names (empty for 0 or 1).
    .PARAMETER Value
    The workload number.
    .EXAMPLE
    ConvertFrom-SctCoMgmtWorkloadFlag -Value 18   # Compliance policies, Windows Update policies
    .NOTES
    NOT VERIFIED against a live site. The values are as listed on the Microsoft page below.
    .LINK
    https://learn.microsoft.com/troubleshoot/mem/intune/comanage-configmgr/troubleshoot-co-management-workloads
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][int] $Value)
    # An array of pairs, not [ordered]@{}: an ordered dictionary with integer keys is indexed by position,
    # which gave wrong answers in an early version.
    $map = @(
        @{ Flag = 2; Name = 'Compliance policies' }
        @{ Flag = 4; Name = 'Resource access policies' }
        @{ Flag = 8; Name = 'Device configuration' }
        @{ Flag = 16; Name = 'Windows Update policies' }
        @{ Flag = 32; Name = 'Endpoint Protection' }
        @{ Flag = 64; Name = 'Client apps' }
        @{ Flag = 128; Name = 'Office Click-to-Run apps' }
    )
    $names = @()
    foreach ($entry in $map) {
        if (($Value -band $entry.Flag) -eq $entry.Flag) { $names += $entry.Name }
    }
    , $names   # the leading comma keeps an empty or one-item result an array
}

function Test-SctSiteVersion {
    <#
    .SYNOPSIS
    Reads the site version and reports whether Microsoft still supports it.
    .DESCRIPTION
    Check SCT.SITE.001.
    READS: SMS_Site (Version, BuildNumber) for the site.
    DECIDES: looks the build number up in the support table (Get-SctSupportTable). Fail = past its support end
    date, or an old build that is not in the table. Warning = support ends within -WarnDays. Pass = supported.
    Info = the build is newer than the table (update the table). Investigate = the site was not returned.
    WHY: an unsupported site no longer gets security or quality fixes from Microsoft.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER WarnDays
    Days before the support end date at which the check starts to warn. Default 90: this toolkit's convention, not a Microsoft number.
    .PARAMETER AsOf
    Date to judge against. Default: today. Exists so tests give the same answer on any day.
    .EXAMPLE
    Test-SctSiteVersion -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [int] $WarnDays = 90,
        [datetime] $AsOf = (Get-Date)
    )
    $id = 'SCT.SITE.001'; $name = 'Site version is in support'; $area = 'Site'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions'
    $site = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT SiteCode, Version, BuildNumber, Type FROM SMS_Site WHERE SiteCode='{0}'" -f $SiteCode)) | Select-Object -First 1
    if (-not $site) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary "Site '$SiteCode' was not returned by the SMS Provider."
    }
    # Match on the build number (9141), not the version text (5.00.9141.1000): hotfixes change the text.
    $build = [int]$site.BuildNumber
    $table = Get-SctSupportTable
    $row = $table | Where-Object { $_.Build -eq $build } | Select-Object -First 1
    $data = [pscustomobject]@{ Version = [string]$site.Version; Build = $build; Release = $null; SupportEnd = $null; DaysLeft = $null }
    if (-not $row) {
        # Unknown build: newer than the table means the table is stale (Info); older means long unsupported (Fail).
        $newest = ($table | Measure-Object -Property Build -Maximum).Maximum
        if ($build -gt $newest) {
            return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
                -Summary "Build $build is newer than this module's support table. Update the table."
        }
        return New-SctResult -Id $id -Name $name -Area $area -Status Fail -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "Build $build is not in Microsoft's list of supported versions."
    }
    $daysLeft = [int][math]::Floor(($row.SupportEnd - $AsOf.Date).TotalDays)
    $data.Release = $row.Version; $data.SupportEnd = $row.SupportEnd; $data.DaysLeft = $daysLeft
    $endText = $row.SupportEnd.ToString('yyyy-MM-dd')
    if ($daysLeft -lt 0) {
        $status = 'Fail'; $summary = "Version $($row.Version) went out of support on $endText."
    }
    elseif ($daysLeft -le $WarnDays) {
        $status = 'Warning'; $summary = "Version $($row.Version) leaves support on $endText ($daysLeft days)."
    }
    else {
        $status = 'Pass'; $summary = "Version $($row.Version) is supported until $endText."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctCoManagement {
    <#
    .SYNOPSIS
    Reports whether co-management is configured at the site.
    .DESCRIPTION
    Check SCT.COMGMT.001.
    READS: SMS_ConfigurationPolicy rows whose name starts with CoMgmtSettings (CoMgmtSettingsProd is production;
    the others are pilot policies) and whether each is assigned.
    DECIDES: always Info. Says not configured, configured for production, or policies exist but production is not assigned.
    WHY: co-management is the bridge to Intune; everything else in a move to Intune builds on it.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctCoManagement -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the policy names are not documented by Microsoft. Returns little until a tenant is attached.
    Workload slider positions are read by Test-SctCoMgmtWorkload.
    .LINK
    https://learn.microsoft.com/intune/configmgr/comanage/how-to-enable
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.COMGMT.001'; $name = 'Co-management is configured'; $area = 'Co-management'
    $source = 'https://learn.microsoft.com/intune/configmgr/comanage/how-to-enable'
    $policies = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT LocalizedDisplayName, IsAssigned FROM SMS_ConfigurationPolicy WHERE LocalizedDisplayName LIKE 'CoMgmtSettings%'")
    $data = @($policies | ForEach-Object {
            [pscustomobject]@{ Policy = [string]$_.LocalizedDisplayName; IsAssigned = [bool]$_.IsAssigned }
        })
    # CoMgmtSettingsProd is the production policy; any other CoMgmtSettings* policy is a pilot.
    $prod = $data | Where-Object { $_.Policy -eq 'CoMgmtSettingsProd' } | Select-Object -First 1
    if ($data.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'Co-management is not configured at this site.'
    }
    $pilotCount = @($data | Where-Object { $_.Policy -ne 'CoMgmtSettingsProd' -and $_.IsAssigned }).Count
    if ($prod -and $prod.IsAssigned) {
        $summary = "Co-management is enabled for production. Assigned pilot policies: $pilotCount."
    }
    else {
        $summary = "Co-management policies exist but production is not assigned. Assigned pilot policies: $pilotCount."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctClientPush {
    <#
    .SYNOPSIS
    Reports whether automatic site-wide client push is on and whether it may fall back to NTLM.
    .DESCRIPTION
    Check SCT.CLIENT.001.
    READS: SMS_SCI_SCProperty for item type SMS_DISCOVERY_DATA_MANAGER: property SETTINGS (Value1 = Active means
    automatic push is on) and ENABLEKERBEROSCHECK (Value 3 = NTLM fallback allowed; 2 = not allowed; any other
    value = unknown).
    DECIDES: Warning when automatic push is on, or when NTLM fallback is allowed. Pass otherwise. Investigate when the
    setting is not found.
    WHY: automatic push reinstalls clients you remove during a cutover, and push with NTLM fallback is a known
    way to capture and relay the push account's credentials.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctClientPush -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    VERIFIED on 2603: Active and the value 2 were compared with the console (automatic push ticked, NTLM
    fallback not ticked) and matched. Until 0.12.0 the check read the value the wrong way round and reported
    fallback as allowed on that site. The value 3 (fallback allowed) was not seen on a live site; it is taken
    from what community tools read. Neither property is documented by Microsoft.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLIENT.001'; $name = 'Automatic client push is off'; $area = 'Client deployment'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation'
    $props = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT PropertyName, Value, Value1 FROM SMS_SCI_SCProperty WHERE SiteCode='{0}' AND ItemType='SMS_DISCOVERY_DATA_MANAGER'" -f $SiteCode))
    $settings = $props | Where-Object { $_.PropertyName -eq 'SETTINGS' } | Select-Object -First 1
    $kerberos = $props | Where-Object { $_.PropertyName -eq 'ENABLEKERBEROSCHECK' } | Select-Object -First 1
    if (-not $settings) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The client push setting was not found in the site control data.'
    }
    # 3 = fallback to NTLM allowed, 2 = not allowed (2 confirmed against the console on 2603).
    # $ntlmFallback stays $null (unknown) when the property is missing or holds another value.
    $autoPush = ([string]$settings.Value1 -eq 'Active')
    $ntlmFallback = $null
    if ($kerberos) {
        if ([int]$kerberos.Value -eq 3) { $ntlmFallback = $true }
        elseif ([int]$kerberos.Value -eq 2) { $ntlmFallback = $false }
    }
    $data = [pscustomobject]@{ AutomaticClientPush = $autoPush; NtlmFallbackAllowed = $ntlmFallback }
    if ($autoPush) {
        $status = 'Warning'; $summary = 'Automatic site-wide client push is on. It reinstalls removed clients and must be off before a cutover.'
    }
    else {
        $status = 'Pass'; $summary = 'Automatic site-wide client push is off.'
    }
    if ($ntlmFallback) {
        $status = 'Warning'; $summary = $summary + ' Client push may fall back to NTLM.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctInactiveClient {
    <#
    .SYNOPSIS
    Reports the share of clients in All Systems that the site counts as inactive.
    .DESCRIPTION
    Check SCT.CLIENT.002.
    READS: SMS_CH_SummaryCurrent for one collection (ClientsActive, ClientsInactive, ClientsTotal). The share is inactive / (active + inactive). ClientsTotal is NOT used as the total: on a live site it is the number of members of the collection, including devices that have no client.
    DECIDES: Warning when the inactive share is above -MaxInactivePercent. Pass otherwise. Info when the site has
    no clients. Investigate when no summary row exists.
    WHY: inactive clients are devices nobody is managing; in a migration they are the ones that get left behind.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER MaxInactivePercent
    Limit in percent. Default 10: this toolkit's convention, not a Microsoft limit.
    .PARAMETER CollectionId
    Collection to read. Default SMS00001 (All Systems).
    .EXAMPLE
    Test-SctInactiveClient -SiteCode CON -MaxInactivePercent 5
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/core/clients/status/sms_ch_summarycurrent-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [double] $MaxInactivePercent = 10,
        [string] $CollectionId = 'SMS00001'
    )
    $id = 'SCT.CLIENT.002'; $name = 'Inactive clients are within the limit'; $area = 'Client health'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/core/clients/status/sms_ch_summarycurrent-server-wmi-class'
    $row = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT ClientsTotal, ClientsActive, ClientsInactive FROM SMS_CH_SummaryCurrent WHERE CollectionID='{0}'" -f $CollectionId)) | Select-Object -First 1
    if (-not $row) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary "No client summary was returned for collection $CollectionId."
    }
    # Clients = active + inactive. ClientsTotal is the collection's member count and includes devices with no
    # client at all (first live run: ClientsTotal 10, of which 2 were clients). It is kept in Data as Members.
    $active = [int]$row.ClientsActive; $inactive = [int]$row.ClientsInactive
    $total = $active + $inactive
    $members = [int]$row.ClientsTotal
    # No clients: report it as a fact and avoid dividing by zero.
    if ($total -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source `
            -Data ([pscustomobject]@{ Total = 0; Inactive = 0; InactivePercent = 0; Members = $members }) -Summary "The site reports no clients ($members devices in the collection)."
    }
    $percent = [math]::Round(100 * $inactive / $total, 1)
    $data = [pscustomobject]@{ Total = $total; Inactive = $inactive; InactivePercent = $percent; Members = $members }
    if ($percent -gt $MaxInactivePercent) { $status = 'Warning' } else { $status = 'Pass' }
    $without = $members - $total
    $extra = ''
    if ($without -gt 0) { $extra = " $without more devices in the collection have no client." }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data `
        -Summary ("$inactive of $total clients are inactive ($percent%). Limit: $MaxInactivePercent%." + $extra)
}

function Test-SctClientOperatingSystem {
    <#
    .SYNOPSIS
    Counts clients by server and workstation operating systems.
    .DESCRIPTION
    Check SCT.CLIENT.006.
    READS: SMS_R_System where Client = 1 (OperatingSystemNameandVersion).
    DECIDES: always Info. Counts records whose operating system text contains "Server" or "Workstation"; the rest are "other".
    WHY: Intune does not manage Windows Server in production, so servers need their own plan before a site is removed.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctClientOperatingSystem -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: that the text always contains "Server" or "Workstation". A large "other" count means the match needs work.
    Reads one row per client, so it is the slowest check on a large site.
    .LINK
    https://learn.microsoft.com/azure/azure-arc/servers/modernize-server-management
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLIENT.006'; $name = 'Servers and workstations among clients'; $area = 'Client deployment'
    $source = 'https://learn.microsoft.com/azure/azure-arc/servers/modernize-server-management'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT ResourceId, OperatingSystemNameandVersion FROM SMS_R_System WHERE Client = 1')
    $total = $rows.Count
    # The text looks like "Microsoft Windows NT Server 10.0" or "... Workstation 10.0" (NOT VERIFIED).
    $servers = @($rows | Where-Object { [string]$_.OperatingSystemNameandVersion -match 'Server' }).Count
    $workstations = @($rows | Where-Object { [string]$_.OperatingSystemNameandVersion -match 'Workstation' }).Count
    $data = [pscustomobject]@{ Total = $total; Workstations = $workstations; Servers = $servers; Other = ($total - $servers - $workstations) }
    if ($total -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no client records.'
    }
    $summary = "$total clients: $workstations workstations, $servers servers, $($data.Other) other."
    if ($servers -gt 0) { $summary = $summary + ' Servers need their own plan; Intune does not manage Windows Server in production.' }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctApplication {
    <#
    .SYNOPSIS
    Counts applications, and how many are deployed, retired or superseded.
    .DESCRIPTION
    Check SCT.REPL.001.
    READS: SMS_Application where IsLatest = 1 (IsDeployed, IsExpired, IsSuperseded, NumberOfDeploymentTypes).
    DECIDES: always Info, with the counts.
    WHY: every deployed application has to be rebuilt in Intune (usually as a Win32 app). The deployed count is
    the size of that job; retired and superseded ones usually do not need to move.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctApplication -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/app-management/deployment/win32
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.001'; $name = 'Applications to replace'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/app-management/deployment/win32'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT CI_ID, IsDeployed, IsExpired, IsSuperseded, NumberOfDeploymentTypes FROM SMS_Application WHERE IsLatest = 1')
    # IsLatest = 1 skips older revisions of the same application. IsExpired is what the console calls Retired.
    $deploymentTypes = 0
    foreach ($row in $rows) { $deploymentTypes += [int]$row.NumberOfDeploymentTypes }
    $data = [pscustomobject]@{
        Total           = $rows.Count
        Deployed        = @($rows | Where-Object { $_.IsDeployed }).Count
        Retired         = @($rows | Where-Object { $_.IsExpired }).Count
        Superseded      = @($rows | Where-Object { $_.IsSuperseded }).Count
        DeploymentTypes = $deploymentTypes
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($data.Total) applications with $deploymentTypes deployment types: $($data.Deployed) deployed, $($data.Retired) retired, $($data.Superseded) superseded."
}

function Test-SctTaskSequence {
    <#
    .SYNOPSIS
    Counts task sequences, and how many deploy an operating system.
    .DESCRIPTION
    Check SCT.REPL.003.
    READS: SMS_TaskSequencePackage (BootImageID).
    DECIDES: always Info. A task sequence with a boot image is counted as operating system deployment.
    WHY: task sequences have no direct Intune equivalent; operating system deployment moves to Windows Autopilot
    and the others to apps or scripts.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctTaskSequence -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/autopilot/tutorial/autopilot-scenarios
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.003'; $name = 'Task sequences to replace'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/autopilot/tutorial/autopilot-scenarios'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT PackageID, BootImageID FROM SMS_TaskSequencePackage')
    # A task sequence that references a boot image is taken to deploy an operating system.
    $withBootImage = @($rows | Where-Object { [string]$_.BootImageID }).Count
    $data = [pscustomobject]@{ Total = $rows.Count; WithBootImage = $withBootImage; WithoutBootImage = ($rows.Count - $withBootImage) }
    $summary = "$($data.Total) task sequences: $withBootImage use a boot image (operating system deployment), $($data.WithoutBootImage) do not."
    if ($data.Total -gt 0) { $summary = $summary + ' Task sequences have no direct Intune equivalent.' }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctSoftwareUpdatePoint {
    <#
    .SYNOPSIS
    Reports whether the site has software update points.
    .DESCRIPTION
    Check SCT.SUP.001.
    READS: SMS_SystemResourceList where RoleName is "SMS Software Update Point".
    DECIDES: always Info, with the server names.
    WHY: clients that scan against WSUS keep pointing at it after the site is gone unless their scan source
    settings are cleaned up first.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctSoftwareUpdatePoint -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the exact role name string.
    .LINK
    https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SUP.001'; $name = 'Software update points in use'; $area = 'Software updates'
    $source = 'https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT ServerName, RoleName, SiteCode FROM SMS_SystemResourceList WHERE RoleName='SMS Software Update Point'")
    $servers = @($rows | ForEach-Object { [string]$_.ServerName } | Sort-Object -Unique)
    $data = [pscustomobject]@{ Count = $servers.Count; Servers = $servers }
    if ($servers.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no software update point.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($servers.Count) software update point(s). Devices that scan against WSUS need their scan source settings cleaned up before the site is removed."
}

function Test-SctSiteBackupTask {
    <#
    .SYNOPSIS
    Reports whether the built-in site backup maintenance task is enabled.
    .DESCRIPTION
    Check SCT.SITE.002.
    READS: SMS_SCI_SQLTask, the task named "Backup SMS Site Server" (Enabled).
    DECIDES: Pass when enabled. Warning when off (the site may be backed up by SQL Server instead; confirm).
    Investigate when the task is not found.
    WHY: a migration changes the site; you want a way back before you start.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctSiteBackupTask -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    An enabled task does not prove that the last backup succeeded.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/backup-and-recovery
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SITE.002'; $name = 'Site backup task is enabled'; $area = 'Site'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/manage/backup-and-recovery'
    $tasks = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT ItemName, TaskName, Enabled, DeviceName, DaysOfWeek FROM SMS_SCI_SQLTask WHERE SiteCode='{0}'" -f $SiteCode))
    # The name is matched on either property because it is not confirmed which one carries it.
    $task = $tasks | Where-Object { $_.TaskName -eq 'Backup SMS Site Server' -or $_.ItemName -eq 'Backup SMS Site Server' } | Select-Object -First 1
    if (-not $task) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The site backup task was not found in the site control data.'
    }
    $enabled = [bool]$task.Enabled
    $data = [pscustomobject]@{ Enabled = $enabled; DaysOfWeek = $task.DaysOfWeek }
    if ($enabled) {
        $status = 'Pass'; $summary = 'The site backup task is enabled. This does not prove the last backup succeeded.'
    }
    else {
        $status = 'Warning'; $summary = 'The site backup task is off. Confirm that another backup of the site database exists.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctClientPushAccount {
    <#
    .SYNOPSIS
    Lists the client push installation accounts configured at the site.
    .DESCRIPTION
    Check SCT.CLIENT.003.
    READS: SMS_SCI_SCPropertyList where PropertyListName is "Reserved2" (the list of push account names).
    DECIDES: Pass when there are none. Warning when there are any, with the names in Data.
    WHY: push accounts are local administrators on clients. They are a known attack path and must be removed
    when the site is decommissioned.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctClientPushAccount -SiteCode CON).Data.Accounts
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: "Reserved2" is what community tools read; Microsoft does not document it.
    Data holds account names. Keep results out of public places.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLIENT.003'; $name = 'Client push installation accounts'; $area = 'Client deployment'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation'
    $lists = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT PropertyListName, Values FROM SMS_SCI_SCPropertyList WHERE PropertyListName='Reserved2'")
    # 'Reserved2' is the list that holds the push account names (NOT VERIFIED; undocumented).
    $accounts = @($lists | ForEach-Object { $_.Values } | Where-Object { $_ } | ForEach-Object { [string]$_ } | Sort-Object -Unique)
    $data = [pscustomobject]@{ Count = $accounts.Count; Accounts = $accounts }
    if ($accounts.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No client push installation accounts are configured.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($accounts.Count) client push installation account(s). They hold local administrator rights on clients and must be removed at decommission."
}

function Test-SctNetworkAccessAccount {
    <#
    .SYNOPSIS
    Reports whether network access accounts are configured at the site.
    .DESCRIPTION
    Check SCT.ACCT.001.
    READS: SMS_SCI_ClientComp for client component "Software Distribution", property list "Network Access User Names".
    DECIDES: Pass when there are none. Warning when there are any, with the names in Data. Investigate when the
    component is not found.
    WHY: the network access account's password is sent to every client and can be recovered there. With
    Enhanced HTTP or PKI it is usually not needed at all.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctNetworkAccessAccount -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the component and list names are not documented by Microsoft.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts#network-access-account
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.ACCT.001'; $name = 'Network access accounts'; $area = 'Accounts'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts#network-access-account'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_ClientComp WHERE SiteCode='{0}' AND ClientComponentName='Software Distribution'" -f $SiteCode))
    if ($components.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The software distribution client component was not found in the site control data.'
    }
    # PropLists is an embedded array on the component; the account names are the Values of one named list.
    $accounts = @($components | ForEach-Object { $_.PropLists } |
            Where-Object { $_ -and $_.PropertyListName -eq 'Network Access User Names' } |
            ForEach-Object { $_.Values } | Where-Object { $_ } | ForEach-Object { [string]$_ } | Sort-Object -Unique)
    $data = [pscustomobject]@{ Count = $accounts.Count; Accounts = $accounts }
    if ($accounts.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No network access account is configured.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($accounts.Count) network access account(s) configured. Keep their rights minimal and retire them at decommission."
}

function Test-SctDiscoveryMethod {
    <#
    .SYNOPSIS
    Lists which Active Directory and network discovery methods are enabled.
    .DESCRIPTION
    Check SCT.DISC.001.
    READS: SMS_SCI_Component rows whose name contains DISCOVERY; for System, User, Group and Forest discovery,
    property SETTINGS (Value1 = ACTIVE means enabled); for Network Discovery, property "Discovery Enabled"
    (Value1 = TRUE means enabled). Heartbeat Discovery is read from SMS_SCI_ClientConfig, item
    "Client Properties", property "Enable Heartbeat DDR" (Value = 1 means enabled).
    DECIDES: Warning when Heartbeat Discovery is found and off (clients then drop to inactive and their records
    age out). Otherwise Info, listing the enabled methods. Investigate when no discovery component is found.
    (Maintainer's decision, 2026-12-07.)
    WHY: discovery keeps creating device records from Active Directory. It has to be off before decommission and
    it shows how much the site still depends on AD DS.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctDiscoveryMethod -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. All setting names and values were seen on a live 2603 site (0.12.0);
    before that, Network Discovery was read from the wrong property and Heartbeat Discovery was not covered.
    Heartbeat Discovery is how clients report that they are alive; it is expected to be on while clients exist.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/run-discovery
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.DISC.001'; $name = 'Discovery methods that are enabled'; $area = 'Discovery'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/run-discovery'
    # Component name in the site control data -> the name the console shows. Network Discovery keeps its
    # switch in another property than the Active Directory methods; Heartbeat Discovery is a client setting
    # and is read further down.
    $known = @(
        @{ Component = 'SMS_AD_SYSTEM_DISCOVERY_AGENT'; Method = 'Active Directory System Discovery' }
        @{ Component = 'SMS_AD_USER_DISCOVERY_AGENT'; Method = 'Active Directory User Discovery' }
        @{ Component = 'SMS_AD_SECURITY_GROUP_DISCOVERY_AGENT'; Method = 'Active Directory Group Discovery' }
        @{ Component = 'SMS_AD_FOREST_DISCOVERY_MANAGER'; Method = 'Active Directory Forest Discovery' }
        @{ Component = 'SMS_NETWORK_DISCOVERY'; Method = 'Network Discovery'; Property = 'Discovery Enabled'; OnValue = 'TRUE' }
    )
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND ComponentName LIKE '%DISCOVERY%'" -f $SiteCode))
    $data = @()
    foreach ($entry in $known) {
        $component = $components | Where-Object { $_.ComponentName -eq $entry.Component } | Select-Object -First 1
        if (-not $component) { continue }   # not every site has every method's component
        $propertyName = 'SETTINGS'; $onValue = 'ACTIVE'
        if ($entry.ContainsKey('Property')) { $propertyName = $entry.Property; $onValue = $entry.OnValue }
        $setting = @($component.Props) | Where-Object { $_ -and $_.PropertyName -eq $propertyName } | Select-Object -First 1
        $enabled = $false
        if ($setting) { $enabled = ([string]$setting.Value1 -eq $onValue) }
        $data += [pscustomobject]@{ Method = $entry.Method; Enabled = $enabled }
    }
    # Heartbeat Discovery lives with the client configuration, not with the server components.
    $clientConfig = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_ClientConfig WHERE SiteCode='{0}' AND ItemName='Client Properties'" -f $SiteCode))
    $heartbeat = Get-SctSciProperty -Item ($clientConfig | Select-Object -First 1) -Name 'Enable Heartbeat DDR'
    if ($null -ne $heartbeat) {
        $data += [pscustomobject]@{ Method = 'Heartbeat Discovery'; Enabled = ([int]$heartbeat -ne 0) }
    }
    if ($data.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'No discovery components were found in the site control data.'
    }
    $enabledNames = @($data | Where-Object { $_.Enabled } | ForEach-Object { $_.Method })
    if ($enabledNames.Count -eq 0) {
        $summary = 'No discovery method is enabled.'
    }
    else {
        $summary = "Enabled: $($enabledNames -join ', '). Discovery must be turned off before the site is decommissioned."
    }
    $status = 'Info'
    $heartbeatRow = $data | Where-Object { $_.Method -eq 'Heartbeat Discovery' } | Select-Object -First 1
    if ($heartbeatRow -and -not $heartbeatRow.Enabled) {
        $status = 'Warning'
        $summary += ' Heartbeat Discovery is off: clients cannot report that they are alive, so they turn inactive and their records age out.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Get-SctPolicyXml {
    <#
    .SYNOPSIS
    Returns the definition XML of one configuration policy, or nothing if it does not exist. Unit tests replace this.
    .DESCRIPTION
    SDMPackageXML is a "lazy" property: a query returns it empty, and it is only filled when the single object
    is fetched again. That second fetch is done here, in one place, so tests can mock it.
    Internal: not exported.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER Name
    LocalizedDisplayName of the policy, for example CoMgmtSettingsProd.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $Name,
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $policy = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_ConfigurationPolicy WHERE LocalizedDisplayName='{0}'" -f $Name)) | Select-Object -First 1
    if (-not $policy) { return }
    # The definition is a lazy property: it is only filled when the single object is fetched again.
    $full = $policy | Get-CimInstance -ErrorAction Stop
    [string]$full.SDMPackageXML
}

function Test-SctCoMgmtWorkload {
    <#
    .SYNOPSIS
    Reads which co-management workloads are switched to Intune for production.
    .DESCRIPTION
    Check SCT.COMGMT.002.
    READS: the definition XML of policy CoMgmtSettingsProd. Takes every Rule in it (name and constant value),
    picks the rule whose name contains "Workload", or the third rule when none does, and decodes its number
    with ConvertFrom-SctCoMgmtWorkloadFlag.
    DECIDES: Pass when all seven workloads are on Intune. Info when none or some are (lists them). Info when no
    production policy exists. Investigate when the number cannot be read.
    WHY: a workload still on Configuration Manager stops working when the client is removed.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctCoMgmtWorkload -SiteCode CON).Data.OnIntune
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the policy layout is not documented. Data.Rules returns every rule found, so the layout can
    be confirmed on a live site and this check corrected.
    .LINK
    https://learn.microsoft.com/intune/configmgr/comanage/how-to-switch-workloads
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.COMGMT.002'; $name = 'Co-management workloads on Intune'; $area = 'Co-management'
    $source = 'https://learn.microsoft.com/intune/configmgr/comanage/how-to-switch-workloads'
    $xml = Get-SctPolicyXml -Name 'CoMgmtSettingsProd' -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession
    if (-not $xml) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source `
            -Summary 'No production co-management policy exists, so no workloads are switched.'
    }
    $document = New-Object System.Xml.XmlDocument
    $document.LoadXml($xml)
    # local-name() ignores XML namespaces, which this document uses heavily and which may differ by version.
    $rules = @()
    foreach ($rule in $document.SelectNodes("//*[local-name()='Rule']")) {
        $nameNode = $rule.SelectSingleNode(".//*[local-name()='DisplayName']")
        $valueNode = $rule.SelectSingleNode(".//*[local-name()='ConstantValue']")
        $resourceId = ''; $value = $null
        if ($nameNode) { $resourceId = $nameNode.GetAttribute('ResourceId') }
        if ($valueNode) { $value = $valueNode.GetAttribute('Value') }
        $rules += [pscustomobject]@{ ResourceId = $resourceId; Value = $value }
    }
    # Best guess at the layout (NOT VERIFIED): a rule named for the workloads, else the third rule.
    # Every rule is returned in Data.Rules so a lab run shows what the real layout is.
    $workloadRule = $rules | Where-Object { $_.ResourceId -match 'Workload' } | Select-Object -First 1
    if (-not $workloadRule -and $rules.Count -ge 3) { $workloadRule = $rules[2] }
    $number = 0
    if (-not $workloadRule -or -not [int]::TryParse([string]$workloadRule.Value, [ref]$number)) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Data ([pscustomobject]@{ Rules = $rules }) -Summary 'The policy exists but its workload value could not be read. The policy layout differs from what this check expects.'
    }
    $onIntune = ConvertFrom-SctCoMgmtWorkloadFlag -Value $number
    $data = [pscustomobject]@{ WorkloadValue = $number; OnIntune = $onIntune; Rules = $rules }
    if ($onIntune.Count -eq 7) {
        $status = 'Pass'; $summary = 'All seven workloads are switched to Intune for production.'
    }
    elseif ($onIntune.Count -eq 0) {
        $status = 'Info'; $summary = 'No workload is switched to Intune for production.'
    }
    else {
        $status = 'Info'; $summary = "$($onIntune.Count) of 7 workloads are on Intune for production: $($onIntune -join ', ')."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Get-SctCoManagementState {
    <#
    .SYNOPSIS
    Reads the per-client co-management state rows. Shared by two checks.
    .DESCRIPTION
    Returns SMS_Client_ComanagementState rows (ComgmtPolicyPresent, MDMEnrolled, HybridAADJoined, AADJoined).
    Used by Test-SctCoManagedDevice and Test-SctDeviceJoinState. Internal: not exported.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .NOTES
    NOT VERIFIED: class and property names are not documented by Microsoft.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
        -Query 'SELECT ResourceID, ComgmtPolicyPresent, MDMEnrolled, HybridAADJoined, AADJoined FROM SMS_Client_ComanagementState'
}

function Test-SctCoManagedDevice {
    <#
    .SYNOPSIS
    Counts clients that report a co-management state and how many of them are enrolled in Intune.
    .DESCRIPTION
    Check SCT.COMGMT.005.
    READS: SMS_Client_ComanagementState (MDMEnrolled, ComgmtPolicyPresent).
    DECIDES: always Info, with the counts.
    WHY: a client that is not enrolled in Intune is unmanaged the moment its Configuration Manager client is removed.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctCoManagedDevice -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: data source is not documented by Microsoft. Returns nothing until co-management is enabled.
    .LINK
    https://learn.microsoft.com/intune/configmgr/comanage/how-to-monitor
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.COMGMT.005'; $name = 'Clients enrolled in Intune'; $area = 'Co-management'
    $source = 'https://learn.microsoft.com/intune/configmgr/comanage/how-to-monitor'
    $rows = @(Get-SctCoManagementState -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession)
    $enrolled = @($rows | Where-Object { $_.MDMEnrolled }).Count
    $data = [pscustomobject]@{
        Reporting     = $rows.Count
        Enrolled      = $enrolled
        NotEnrolled   = ($rows.Count - $enrolled)
        PolicyPresent = @($rows | Where-Object { $_.ComgmtPolicyPresent }).Count
    }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No client reports a co-management state.'
    }
    $summary = "$($rows.Count) clients report a co-management state: $enrolled enrolled in Intune, $($data.NotEnrolled) not."
    if ($data.NotEnrolled -gt 0) { $summary = $summary + ' A client that is not enrolled is unmanaged once its Configuration Manager client is removed.' }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctDeviceJoinState {
    <#
    .SYNOPSIS
    Counts clients by join state: hybrid joined, Microsoft Entra joined, or neither.
    .DESCRIPTION
    Check SCT.JOIN.001.
    READS: SMS_Client_ComanagementState (HybridAADJoined, AADJoined).
    DECIDES: always Info, with the counts.
    WHY: hybrid joined devices still depend on AD DS. Moving off AD DS means re-provisioning them as Microsoft
    Entra joined; this count is the size of that job.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctDeviceJoinState -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    Covers only clients that report a co-management state. NOT VERIFIED: data source is not documented.
    .LINK
    https://learn.microsoft.com/intune/solutions/cloud-native-endpoints/entra-join-types
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.JOIN.001'; $name = 'Device join state'; $area = 'Identity'
    $source = 'https://learn.microsoft.com/intune/solutions/cloud-native-endpoints/entra-join-types'
    $rows = @(Get-SctCoManagementState -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession)
    $hybrid = @($rows | Where-Object { $_.HybridAADJoined }).Count
    # A hybrid joined device may report both flags; count it once, as hybrid.
    $entra = @($rows | Where-Object { $_.AADJoined -and -not $_.HybridAADJoined }).Count
    $data = [pscustomobject]@{ Reporting = $rows.Count; HybridJoined = $hybrid; EntraJoined = $entra; Neither = ($rows.Count - $hybrid - $entra) }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No client reports a join state.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($rows.Count) clients report a join state: $hybrid hybrid joined, $entra Microsoft Entra joined, $($data.Neither) neither."
}

function Test-SctCloudManagementGateway {
    <#
    .SYNOPSIS
    Reports whether the site has cloud management gateway connection points.
    .DESCRIPTION
    Check SCT.CLOUD.001.
    READS: SMS_SystemResourceList where RoleName is "SMS Cloud Proxy Connector".
    DECIDES: always Info, with the server names.
    WHY: internet-only clients talk to the site through the gateway, and the gateway is an Azure resource that
    has to be deleted from the console, not left behind.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctCloudManagementGateway -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    Shows that a gateway is set up, not whether it is healthy. NOT VERIFIED: the role name string.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/cmg/modify-cloud-management-gateway#delete-the-service
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLOUD.001'; $name = 'Cloud management gateway in use'; $area = 'Cloud attach'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/cmg/modify-cloud-management-gateway#delete-the-service'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT ServerName, RoleName, SiteCode FROM SMS_SystemResourceList WHERE RoleName='SMS Cloud Proxy Connector'")
    $servers = @($rows | ForEach-Object { [string]$_.ServerName } | Sort-Object -Unique)
    $data = [pscustomobject]@{ ConnectionPoints = $servers.Count; Servers = $servers }
    if ($servers.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no cloud management gateway connection point.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($servers.Count) cloud management gateway connection point(s). Internet-only clients must be handled before the gateway is deleted, and it must be deleted from the console."
}

function Test-SctPxePassword {
    <#
    .SYNOPSIS
    Reports distribution points that answer PXE requests without a password.
    .DESCRIPTION
    Check SCT.SEC.001.
    READS: SMS_SCI_SysResUse for role "SMS Distribution Point"; properties IsPXE (1 = PXE on), PXEPassword
    (Value1 filled = a password is set) and SupportUnknownMachines (1 = answers unknown computers).
    DECIDES: Pass when no distribution point has PXE on, or all PXE ones have a password. Warning when any has none.
    WHY: without a PXE password anyone on the network can start a deployment and read what the task sequence
    carries, including accounts. Idea from Misconfiguration Manager (PXE credential theft); no code copied.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctPxePassword -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the property names. The check cannot judge how strong a password is.
    .LINK
    https://learn.microsoft.com/intune/configmgr/osd/deploy-use/use-pxe-to-deploy-windows-over-the-network
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SEC.001'; $name = 'PXE distribution points have a password'; $area = 'Security'
    $source = 'https://learn.microsoft.com/intune/configmgr/osd/deploy-use/use-pxe-to-deploy-windows-over-the-network'
    $roles = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_SysResUse WHERE SiteCode='{0}' AND RoleName='SMS Distribution Point'" -f $SiteCode))
    $pxe = 0; $withoutPassword = 0; $unknownComputers = 0
    foreach ($role in $roles) {
        $props = @($role.Props) | Where-Object { $_ }
        $isPxe = $props | Where-Object { $_.PropertyName -eq 'IsPXE' } | Select-Object -First 1
        if (-not $isPxe -or [int]$isPxe.Value -ne 1) { continue }   # only PXE-enabled distribution points matter
        $pxe++
        # The password itself is never read out: only whether the field is filled.
        $password = $props | Where-Object { $_.PropertyName -eq 'PXEPassword' } | Select-Object -First 1
        if (-not $password -or -not [string]$password.Value1) { $withoutPassword++ }
        $unknown = $props | Where-Object { $_.PropertyName -eq 'SupportUnknownMachines' } | Select-Object -First 1
        if ($unknown -and [int]$unknown.Value -eq 1) { $unknownComputers++ }
    }
    $data = [pscustomobject]@{ DistributionPoints = $roles.Count; PxeEnabled = $pxe; WithoutPassword = $withoutPassword; UnknownComputerSupport = $unknownComputers }
    if ($pxe -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "No distribution point has PXE enabled ($($roles.Count) distribution points)."
    }
    if ($withoutPassword -gt 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$withoutPassword of $pxe PXE-enabled distribution points have no PXE password. $unknownComputers accept unknown computers."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "All $pxe PXE-enabled distribution points have a PXE password. $unknownComputers accept unknown computers."
}

function Test-SctBootImageCommandSupport {
    <#
    .SYNOPSIS
    Reports boot images that have command support (the F8 command prompt) enabled.
    .DESCRIPTION
    Check SCT.SEC.002.
    READS: SMS_BootImagePackage (EnableLabShell). The whole object is read: this class refuses a query that names properties.
    DECIDES: Warning when any boot image has it on. Pass otherwise.
    WHY: command support gives anyone at the keyboard a system command prompt during deployment. Useful in a
    lab, a risk in production.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctBootImageCommandSupport -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SEC.002'; $name = 'Boot images have command support off'; $area = 'Security'
    $source = 'https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images'
    $images = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT * FROM SMS_BootImagePackage')
    # SELECT * on purpose. Naming the properties (SELECT PackageID, EnableLabShell ...) makes the SMS Provider
    # answer "Generic failure" for this class; found on the first live run, version 2603.
    $enabled = @($images | Where-Object { $_.EnableLabShell }).Count
    $data = [pscustomobject]@{ BootImages = $images.Count; CommandSupportEnabled = $enabled }
    if ($enabled -gt 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$enabled of $($images.Count) boot images have command support enabled. It gives anyone at the keyboard a system command prompt during deployment."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "None of the $($images.Count) boot images has command support enabled."
}

function Test-SctAdministrator {
    <#
    .SYNOPSIS
    Counts administrative users and, where the role names are returned, Full Administrators.
    .DESCRIPTION
    Check SCT.SEC.003.
    READS: SMS_Admin (LogonName, IsGroup, RoleNames).
    DECIDES: Warning when Full Administrators exceed -MaxFullAdministrators. Pass otherwise. Info when the role
    names come back empty (they may be a lazy property), with the plain count. Investigate when no administrator is returned.
    WHY: a Full Administrator controls every managed device. Fewer is safer, and the list is what has to be
    reviewed before and after a migration.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER MaxFullAdministrators
    Limit. Default 5: this toolkit's convention, not a Microsoft limit.
    .EXAMPLE
    Test-SctAdministrator -SiteCode CON -MaxFullAdministrators 3
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: whether RoleNames is returned by a query. Names are counted, not returned in Data.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/understand/fundamentals-of-role-based-administration
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [int] $MaxFullAdministrators = 5
    )
    $id = 'SCT.SEC.003'; $name = 'Administrative users'; $area = 'Security'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/understand/fundamentals-of-role-based-administration'
    $admins = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT LogonName, IsGroup, RoleNames FROM SMS_Admin')
    # RoleNames may come back empty from a query (lazy property, NOT VERIFIED). If no administrator has any
    # role name, say so instead of reporting "0 Full Administrators".
    $withRoles = @($admins | Where-Object { @($_.RoleNames | Where-Object { $_ }).Count -gt 0 })
    $fullAdmins = @($withRoles | Where-Object { @($_.RoleNames) -contains 'Full Administrator' }).Count
    $data = [pscustomobject]@{
        Administrators     = $admins.Count
        Groups             = @($admins | Where-Object { $_.IsGroup }).Count
        FullAdministrators = $null
        RolesReturned      = ($withRoles.Count -gt 0)
    }
    if ($admins.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No administrative users were returned.'
    }
    if ($withRoles.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$($admins.Count) administrative users or groups. Their roles were not returned, so Full Administrators could not be counted."
    }
    $data.FullAdministrators = $fullAdmins
    if ($fullAdmins -gt $MaxFullAdministrators) { $status = 'Warning' } else { $status = 'Pass' }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($admins.Count) administrative users or groups, $fullAdmins with the Full Administrator role. Limit: $MaxFullAdministrators."
}

function Test-SctForest {
    <#
    .SYNOPSIS
    Counts the Active Directory forests the hierarchy knows about.
    .DESCRIPTION
    Check SCT.SEC.004.
    READS: SMS_ADForest (ForestFQDN).
    DECIDES: always Info, with the forest names.
    WHY: one hierarchy that manages several forests or security tiers links their security: whoever controls the
    site controls devices in all of them. Idea from Misconfiguration Manager; no code copied.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctForest -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: class and property name.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/communications-between-endpoints
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SEC.004'; $name = 'Forests managed by the hierarchy'; $area = 'Security'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/communications-between-endpoints'
    $forests = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT ForestFQDN FROM SMS_ADForest')
    $names = @($forests | ForEach-Object { [string]$_.ForestFQDN } | Where-Object { $_ } | Sort-Object -Unique)
    $data = [pscustomobject]@{ Count = $names.Count; Forests = $names }
    if ($names.Count -gt 1) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "The hierarchy knows $($names.Count) forests. One hierarchy that manages several forests or security tiers links their security."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "The hierarchy knows $($names.Count) forest."
}

function Get-SctWorstStatus {
    <#
    .SYNOPSIS
    Turns summarizer rows into one status. Shared by the component and site system checks.
    .DESCRIPTION
    Both summarizer classes use Status 0 = OK, 1 = warning, 2 = critical. Any critical row gives Fail, any
    warning row gives Warning, no rows gives Investigate, otherwise Pass. Returns Status, Summary and Data (counts and
    the names of the critical rows). Internal: not exported.
    .PARAMETER Rows
    Rows from a summarizer class.
    .PARAMETER NameProperty
    Property that names a row (ComponentName or Role).
    .PARAMETER What
    Words used in the summary, for example "site components".
    #>
    [CmdletBinding()]
    param($Rows, [string] $NameProperty, [string] $What)
    $rows = @($Rows)
    $critical = @($rows | Where-Object { [int]$_.Status -eq 2 })
    $warning = @($rows | Where-Object { [int]$_.Status -eq 1 })
    $data = [pscustomobject]@{
        Total    = $rows.Count
        Critical = $critical.Count
        Warning  = $warning.Count
        Names    = @($critical | ForEach-Object { [string]$_.$NameProperty } | Sort-Object -Unique)
    }
    if ($rows.Count -eq 0) { $status = 'Investigate'; $summary = "No $What status was returned." }
    elseif ($critical.Count -gt 0) { $status = 'Fail'; $summary = "$($critical.Count) of $($rows.Count) $What are in a critical state, $($warning.Count) in warning." }
    elseif ($warning.Count -gt 0) { $status = 'Warning'; $summary = "$($warning.Count) of $($rows.Count) $What are in a warning state." }
    else { $status = 'Pass'; $summary = "All $($rows.Count) $What report OK." }
    [pscustomobject]@{ Status = $status; Summary = $summary; Data = $data }
}

function Test-SctComponentStatus {
    <#
    .SYNOPSIS
    Reports site components that are in a warning or critical state since midnight.
    .DESCRIPTION
    Check SCT.OPS.001.
    READS: SMS_ComponentSummarizer (ComponentName, Status) for one tally interval.
    DECIDES: Fail when any component is critical, Warning when any is in warning, Pass when all are OK, Investigate
    when nothing is returned. This is the same view as Monitoring > Component Status in the console.
    WHY: do not start a migration on a site that is already unhealthy; fix or note it first.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER TallyInterval
    Period to summarize. Default 0001128000100008 = since 12:00 AM. The class needs an interval in every query.
    .EXAMPLE
    (Test-SctComponentStatus -SiteCode CON).Data.Names
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the tally interval value.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/manage/sms_componentsummarizer-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        # Tally interval "since 12:00 AM". Microsoft requires an interval in every query of this class.
        [string] $TallyInterval = '0001128000100008'
    )
    $id = 'SCT.OPS.001'; $name = 'Site components are healthy'; $area = 'Site operations'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/manage/sms_componentsummarizer-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT ComponentName, MachineName, Status FROM SMS_ComponentSummarizer WHERE SiteCode='{0}' AND TallyInterval='{1}'" -f $SiteCode, $TallyInterval))
    $worst = Get-SctWorstStatus -Rows $rows -NameProperty 'ComponentName' -What 'site components'
    New-SctResult -Id $id -Name $name -Area $area -Status $worst.Status -SiteCode $SiteCode -Source $source -Data $worst.Data -Summary $worst.Summary
}

function Test-SctSiteSystemStatus {
    <#
    .SYNOPSIS
    Reports site system roles that are in a warning or critical state.
    .DESCRIPTION
    Check SCT.OPS.002.
    READS: SMS_SiteSystemSummarizer (Role, SiteSystem, Status).
    DECIDES: as Test-SctComponentStatus. Same view as Monitoring > Site System Status in the console.
    WHY: shows servers that are down or out of disk space before you rely on them for a migration.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctSiteSystemStatus -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.OPS.002'; $name = 'Site system roles are healthy'; $area = 'Site operations'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT Role, SiteSystem, Status FROM SMS_SiteSystemSummarizer WHERE SiteCode='{0}'" -f $SiteCode))
    $worst = Get-SctWorstStatus -Rows $rows -NameProperty 'Role' -What 'site system roles'
    New-SctResult -Id $id -Name $name -Area $area -Status $worst.Status -SiteCode $SiteCode -Source $source -Data $worst.Data -Summary $worst.Summary
}

function Test-SctUpdateSync {
    <#
    .SYNOPSIS
    Reports whether the last software update synchronization succeeded.
    .DESCRIPTION
    Check SCT.OPS.003.
    READS: SMS_SUPSyncStatus (LastSyncState). Microsoft documents 6703 = failed and 6707 = out of sync with the
    upstream server.
    DECIDES: Fail on any failed server, Warning on any out-of-sync server, Pass otherwise, Info when the site
    has no synchronization status (no software update point).
    WHY: if updates are not synchronizing, devices may already be behind before update management moves to Intune.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctUpdateSync -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/sum/sms_supsyncstatus-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.OPS.003'; $name = 'Software update synchronization succeeds'; $area = 'Software updates'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/sum/sms_supsyncstatus-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT WSUSServerName, LastSyncState, LastSyncErrorCode, LastSuccessfulSyncTime FROM SMS_SUPSyncStatus WHERE SiteCode='{0}'" -f $SiteCode))
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source `
            -Data ([pscustomobject]@{ Servers = 0; Failed = 0; OutOfSync = 0 }) -Summary 'No software update synchronization status exists for this site.'
    }
    # State numbers from Microsoft's class reference: 6703 = synchronization failed, 6707 = out of sync.
    $failed = @($rows | Where-Object { [int]$_.LastSyncState -eq 6703 }).Count
    $outOfSync = @($rows | Where-Object { [int]$_.LastSyncState -eq 6707 }).Count
    $data = [pscustomobject]@{ Servers = $rows.Count; Failed = $failed; OutOfSync = $outOfSync }
    if ($failed -gt 0) { $status = 'Fail'; $summary = "Synchronization failed on $failed of $($rows.Count) update servers." }
    elseif ($outOfSync -gt 0) { $status = 'Warning'; $summary = "$outOfSync of $($rows.Count) update servers are out of sync with their upstream server." }
    else { $status = 'Pass'; $summary = "No synchronization failure on the $($rows.Count) update server(s)." }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctBoundaryWithoutGroup {
    <#
    .SYNOPSIS
    Reports boundaries that are not a member of any boundary group.
    .DESCRIPTION
    Check SCT.OPS.004.
    READS: SMS_Boundary (GroupCount).
    DECIDES: Warning when any boundary has GroupCount 0. Pass otherwise.
    WHY: clients in a boundary with no group find no management point or content, which shows up as "unhealthy
    clients" that are really a site configuration gap.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctBoundaryWithoutGroup -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.OPS.004'; $name = 'Boundaries belong to a boundary group'; $area = 'Site operations'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT BoundaryID, GroupCount FROM SMS_Boundary')
    $orphans = @($rows | Where-Object { [int]$_.GroupCount -eq 0 }).Count
    $data = [pscustomobject]@{ Boundaries = $rows.Count; WithoutGroup = $orphans }
    if ($orphans -gt 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$orphans of $($rows.Count) boundaries are in no boundary group, so clients there find no site systems."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "All $($rows.Count) boundaries belong to a boundary group."
}

function Test-SctBoundaryGroup {
    <#
    .SYNOPSIS
    Reports boundary groups that have no boundaries or no site systems.
    .DESCRIPTION
    Check SCT.BG.001.
    READS: SMS_BoundaryGroup (Name, MemberCount, SiteSystemCount).
    DECIDES: Warning when any boundary group has no boundaries or no site systems. Pass otherwise. Info when the site has no boundary groups.
    WHY: a boundary group with no site systems gives its clients nowhere to get content or policy from, and one with no boundaries does nothing. Both are leftovers worth cleaning up before the boundaries are used to plan a migration by location.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctBoundaryGroup -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    Group names are not returned in Data, only counts.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_boundarygroup-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.BG.001'; $name = 'Boundary groups have boundaries and site systems'; $area = 'Site operations'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_boundarygroup-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT GroupID, MemberCount, SiteSystemCount FROM SMS_BoundaryGroup')
    $noBoundaries = @($rows | Where-Object { [int]$_.MemberCount -eq 0 }).Count
    $noSiteSystems = @($rows | Where-Object { [int]$_.SiteSystemCount -eq 0 }).Count
    $data = [pscustomobject]@{ BoundaryGroups = $rows.Count; WithoutBoundaries = $noBoundaries; WithoutSiteSystems = $noSiteSystems }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no boundary groups.'
    }
    if ($noBoundaries -gt 0 -or $noSiteSystems -gt 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "Of $($rows.Count) boundary groups, $noSiteSystems have no site systems and $noBoundaries have no boundaries."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "All $($rows.Count) boundary groups have boundaries and site systems."
}

function Test-SctIncrementalCollection {
    <#
    .SYNOPSIS
    Counts collections that use incremental updates and compares the count with Microsoft's guidance.
    .DESCRIPTION
    Check SCT.COLL.001.
    READS: SMS_Collection (RefreshType). Microsoft documents the values 1 = manual, 2 = periodic, 4 = constant (incremental) update; 6 is periodic and incremental together.
    DECIDES: Fail when more than -FailIncremental collections update incrementally. Warning when more than -MaxIncremental do. Pass otherwise. Info when no refresh type is returned (see the note).
    WHY: Microsoft's best-practice page says to keep incrementally updated collections to about 200, because more can delay collection evaluation. Slow evaluation makes pilot and migration collections lag behind reality.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER MaxIncremental
    Above this many incremental collections the check warns. Default 125: this toolkit's default, an early warning before Microsoft's number is reached.
    .PARAMETER FailIncremental
    Above this many the check fails. Default 200, the number in Microsoft's best-practice guidance.
    .EXAMPLE
    Test-SctIncrementalCollection -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: Microsoft marks RefreshType as a lazy property, so a query may return it empty. The check then reports Info instead of a wrong count.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/best-practices-for-collections#limit-incremental-updates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [int] $MaxIncremental = 125,
        [int] $FailIncremental = 200
    )
    $id = 'SCT.COLL.001'; $name = 'Incrementally updated collections are within the limit'; $area = 'Site operations'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/best-practices-for-collections#limit-incremental-updates'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT CollectionID, RefreshType FROM SMS_Collection')
    # RefreshType is a lazy property. If no row carries a value, say so instead of reporting zero.
    $withType = @($rows | Where-Object { $null -ne $_.RefreshType -and [string]$_.RefreshType -ne '' })
    # 4 = incremental only, 6 = incremental and scheduled: test the "4" bit.
    $incremental = @($withType | Where-Object { ([int]$_.RefreshType -band 4) -eq 4 }).Count
    $data = [pscustomobject]@{ Collections = $rows.Count; Incremental = $null; RefreshTypeReturned = ($withType.Count -gt 0) }
    if ($rows.Count -gt 0 -and $withType.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$($rows.Count) collections. Their refresh type was not returned, so incremental collections could not be counted."
    }
    $data.Incremental = $incremental
    if ($incremental -gt $FailIncremental) { $status = 'Fail' } elseif ($incremental -gt $MaxIncremental) { $status = 'Warning' } else { $status = 'Pass' }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$incremental of $($rows.Count) collections update incrementally. Limits: warning above $MaxIncremental, fail above $FailIncremental (Microsoft's guidance is about $FailIncremental)."
}

function Test-SctCollectionVariable {
    <#
    .SYNOPSIS
    Counts collections that have collection variables defined.
    .DESCRIPTION
    Check SCT.COLL.002.
    READS: SMS_Collection (CollectionVariablesCount). Only the count per collection is read; variable names and values are not.
    DECIDES: Warning when any collection has variables, with the number of collections and variables. Pass when none has.
    WHY: collection variables are handed to task sequences and often hold passwords or keys. Misconfiguration Manager lists them as a place credentials are recovered from. They need reviewing, and removing when the site is decommissioned. Idea from Misconfiguration Manager; no code copied.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctCollectionVariable -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    The check cannot tell whether a variable holds a secret. It only tells you where to look: the collection properties, Collection Variables tab.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/core/clients/collections/sms_collection-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.COLL.002'; $name = 'Collections that carry variables'; $area = 'Security'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/core/clients/collections/sms_collection-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT CollectionID, CollectionVariablesCount FROM SMS_Collection WHERE CollectionVariablesCount > 0')
    $variables = 0
    foreach ($row in $rows) { $variables += [int]$row.CollectionVariablesCount }
    $data = [pscustomobject]@{ CollectionsWithVariables = $rows.Count; Variables = $variables }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No collection has collection variables.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($rows.Count) collections carry $variables collection variables. Variables can hold passwords or keys for task sequences; review them."
}

function Test-SctAutoDeploymentRule {
    <#
    .SYNOPSIS
    Counts automatic deployment rules and reports enabled rules whose last run failed.
    .DESCRIPTION
    Check SCT.SUP.002.
    READS: SMS_AutoDeployment (AutoDeploymentEnabled, LastErrorCode, IsServicingPlan).
    DECIDES: Warning when an enabled rule has a last error code other than 0. Info otherwise, with the counts. Info when there are no rules.
    WHY: automatic deployment rules are how the site patches devices. Each enabled rule is something Intune update rings or Windows Autopatch has to take over, and a failing rule means devices may already be behind.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctAutoDeploymentRule -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    A last error code stays until the next successful run; a rule that failed once long ago and has not run since still counts.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/sum/sms_autodeployment-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SUP.002'; $name = 'Automatic deployment rules'; $area = 'Software updates'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/sum/sms_autodeployment-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT AutoDeploymentID, AutoDeploymentEnabled, LastErrorCode, IsServicingPlan FROM SMS_AutoDeployment')
    $enabled = @($rows | Where-Object { $_.AutoDeploymentEnabled })
    $failing = @($enabled | Where-Object { [int]$_.LastErrorCode -ne 0 }).Count
    $data = [pscustomobject]@{
        Rules          = $rows.Count
        Enabled        = $enabled.Count
        ServicingPlans = @($rows | Where-Object { $_.IsServicingPlan }).Count
        EnabledFailing = $failing
    }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no automatic deployment rules.'
    }
    if ($failing -gt 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$failing of $($enabled.Count) enabled automatic deployment rules failed on their last run."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($rows.Count) automatic deployment rules, $($enabled.Count) enabled. Each enabled rule needs a replacement in Intune update policies."
}

function Test-SctPackage {
    <#
    .SYNOPSIS
    Counts classic software distribution packages.
    .DESCRIPTION
    Check SCT.REPL.010.
    READS: SMS_Package where PackageType = 0 (regular software distribution packages; other types are drivers, images and so on). Packages that Configuration Manager created for itself (client package, client piloting package, User State Migration Tool) are counted apart and not reported as work.
    DECIDES: always Info, with the count.
    WHY: classic packages and programs have no Intune equivalent. Each one still in use has to become a Win32 app or a script. This count sits beside the application count as the size of the repackaging job.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctPackage -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: that PackageType 0 excludes everything except classic packages. Whether a package is still deployed is not checked here.
    .LINK
    https://learn.microsoft.com/intune/app-management/deployment/win32
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.010'; $name = 'Packages to replace'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/app-management/deployment/win32'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT PackageID, Name, IsPredefinedPackage FROM SMS_Package WHERE PackageType = 0')
    # Every site has packages Configuration Manager made for itself. They are not the organization's software
    # and are not counted. One is flagged by the product (IsPredefinedPackage); two others are not flagged and
    # are recognised by their fixed names (first live run, version 2603).
    $builtInNames = @('User State Migration Tool for Windows', 'Configuration Manager Client Piloting Package', 'Configuration Manager Client Package')
    $builtIn = @($rows | Where-Object { $_.IsPredefinedPackage -or ($builtInNames -contains [string]$_.Name) }).Count
    $own = $rows.Count - $builtIn
    $data = [pscustomobject]@{ Packages = $own; BuiltIn = $builtIn }
    $summary = "$own classic packages"
    if ($builtIn -gt 0) { $summary = $summary + " (not counting $builtIn that Configuration Manager created for itself)" }
    $summary = $summary + '.'
    if ($own -gt 0) { $summary = $summary + ' Packages have no Intune equivalent; each one in use becomes a Win32 app or a script.' }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctDeployment {
    <#
    .SYNOPSIS
    Counts the deployments the site is running, by type.
    .DESCRIPTION
    Check SCT.REPL.012.
    READS: SMS_DeploymentSummary (FeatureType). Types counted: 1 application, 2 program (classic package), 5 software update, 6 configuration baseline, 7 task sequence; anything else is "other".
    DECIDES: always Info, with the count per type.
    WHY: a deployment is something the site is actively doing to devices. The counts show what is really in use, as opposed to what merely exists, and so what stops when the client is removed.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctDeployment -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: the meaning of each FeatureType number, which is from general product knowledge.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.012'; $name = 'Deployments by type'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT DeploymentID, FeatureType FROM SMS_DeploymentSummary')
    $types = @(
        @{ Type = 1; Name = 'Applications'; Label = 'applications' }
        @{ Type = 2; Name = 'Programs'; Label = 'programs' }
        @{ Type = 5; Name = 'SoftwareUpdates'; Label = 'software updates' }
        @{ Type = 6; Name = 'Baselines'; Label = 'configuration baselines' }
        @{ Type = 7; Name = 'TaskSequences'; Label = 'task sequences' }
    )
    $data = [ordered]@{ Total = $rows.Count }
    $known = 0; $parts = @()
    foreach ($entry in $types) {
        $count = @($rows | Where-Object { [int]$_.FeatureType -eq $entry.Type }).Count
        $data[$entry.Name] = $count; $known += $count
        $parts += "$($entry.Label) $count"
    }
    $data['Other'] = $rows.Count - $known
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data ([pscustomobject]$data) `
        -Summary "$($rows.Count) deployments: $($parts -join ', '), other $($data['Other'])."
}

function Test-SctContentDistribution {
    <#
    .SYNOPSIS
    Reports distribution point groups that have content in an error state.
    .DESCRIPTION
    Check SCT.OPS.005.
    READS: SMS_DPGroupInfo (NumberErrors, NumberInProgress, NumberSuccess) for each distribution point group.
    DECIDES: Warning when any group reports errors. Pass otherwise. Info when the site has no distribution point groups (content sent to single distribution points is not covered).
    WHY: content that failed to reach its distribution points means installs fail in those locations, which shows up during a migration as "the app works here but not there".
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctContentDistribution -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED: that these counters match Monitoring > Distribution Status > Distribution Point Group Status in the console.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_dpgroupinfo-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.OPS.005'; $name = 'Content is distributed without errors'; $area = 'Site operations'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_dpgroupinfo-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT GroupID, NumberErrors, NumberInProgress, NumberSuccess FROM SMS_DPGroupInfo')
    $withErrors = @($rows | Where-Object { [int]$_.NumberErrors -gt 0 }).Count
    $errors = 0; $inProgress = 0
    foreach ($row in $rows) { $errors += [int]$row.NumberErrors; $inProgress += [int]$row.NumberInProgress }
    $data = [pscustomobject]@{ Groups = $rows.Count; GroupsWithErrors = $withErrors; Errors = $errors; InProgress = $inProgress }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no distribution point groups, so group content status could not be read.'
    }
    if ($withErrors -gt 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Warning -SiteCode $SiteCode -Source $source -Data $data `
            -Summary "$withErrors of $($rows.Count) distribution point groups report content errors ($errors in total). $inProgress still in progress."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Pass -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "None of the $($rows.Count) distribution point groups reports content errors. $inProgress still in progress."
}

function Get-SctSciProperty {
    <#
    .SYNOPSIS
    Reads one named property from a site control item (component, client component, role).
    .DESCRIPTION
    Site control items carry their settings in an embedded array called Props. Each entry has a PropertyName and
    three value slots: Value (a number), Value1 and Value2 (text). Which slot holds the setting differs per
    property, so the caller says which one it wants.

    Returns $null when the item or the property is missing, so a check can tell "not there" from "0".

    Internal: not exported.
    .PARAMETER Item
    One row of SMS_SCI_Component, SMS_SCI_ClientComp, SMS_SCI_ClientConfig or SMS_SCI_SysResUse.
    .PARAMETER Name
    The PropertyName to look for.
    .PARAMETER Slot
    Value, Value1 or Value2. Default: Value.
    #>
    [CmdletBinding()]
    param(
        $Item,
        [Parameter(Mandatory = $true)][string] $Name,
        [ValidateSet('Value', 'Value1', 'Value2')][string] $Slot = 'Value'
    )
    if (-not $Item) { return $null }
    $prop = @($Item.Props) | Where-Object { $_ -and $_.PropertyName -eq $Name } | Select-Object -First 1
    if (-not $prop) { return $null }
    $prop.$Slot
}

function Test-SctClientCommunication {
    <#
    .SYNOPSIS
    Reports how clients are allowed to talk to the site: HTTPS only, Enhanced HTTP, or plain HTTP.
    .DESCRIPTION
    Check SCT.CLOUD.004.
    READS: SMS_SCI_Component, component SMS_SITE_COMPONENT_MANAGER, property IISSSLState (a number made of
    flags), and SMS_SCI_SysResUse rows for management points and distribution points, property SslState.
    The flags are read as: 1024 = Enhanced HTTP (the site makes its own certificates for HTTP site systems);
    64 or 128 = HTTP connections are allowed; 32 = clients check the certificate revocation list;
    256 = clients use a PKI certificate when they have one. No HTTP flag and no 1024 = HTTPS only.
    DECIDES: Fail when HTTP is allowed and Enhanced HTTP is off (plain HTTP). Pass for HTTPS only or Enhanced
    HTTP. Investigate when the component or the property is missing. (Maintainer's decision, 2026-12-07.)
    WHY: Microsoft has deprecated plain HTTP client communication. A site on HTTP without Enhanced HTTP should be
    moved before any other project work, and cloud management gateway and co-management features depend on
    HTTPS or Enhanced HTTP.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctClientCommunication -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    VERIFIED on 2603 for one value: 1248 was compared with the console (HTTPS or EHTTP, revocation list
    check on, PKI client certificate off) and matched. The meaning of each flag is not documented by Microsoft
    and is worked out from the values that sites show, so other values (HTTPS only, plain HTTP on older
    versions) are still unproven. The 2603 console no longer offers plain HTTP at all.
    The Fail state (plain HTTP) has not been seen on a live site; the 2603 console no longer offers it.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLOUD.004'; $name = 'Client communication uses HTTPS or Enhanced HTTP'; $area = 'Cloud attach'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND ComponentName='SMS_SITE_COMPONENT_MANAGER'" -f $SiteCode))
    $raw = Get-SctSciProperty -Item ($components | Select-Object -First 1) -Name 'IISSSLState'
    if ($null -eq $raw) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The communication security setting (IISSSLState) was not found in the site control data.'
    }
    $state = [int]$raw
    $enhancedHttp = (($state -band 1024) -ne 0)
    $httpAllowed = (($state -band 192) -ne 0)
    $checksCrl = (($state -band 32) -ne 0)
    $usesPki = (($state -band 256) -ne 0)
    if ($enhancedHttp) { $mode = 'Enhanced HTTP' }
    elseif ($httpAllowed) { $mode = 'HTTP or HTTPS, without Enhanced HTTP' }
    else { $mode = 'HTTPS only' }

    # Each management point and distribution point also says whether it runs on HTTPS itself.
    $roles = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_SysResUse WHERE SiteCode='{0}' AND (RoleName='SMS Management Point' OR RoleName='SMS Distribution Point')" -f $SiteCode))
    $roleData = @()
    foreach ($role in $roles) {
        $ssl = Get-SctSciProperty -Item $role -Name 'SslState'
        $server = [string]$role.NetworkOSPath -replace '^\\\\', ''
        $roleData += [pscustomobject]@{ Role = [string]$role.RoleName; Server = $server; Https = ($null -ne $ssl -and [int]$ssl -ne 0) }
    }
    $httpsRoles = @($roleData | Where-Object { $_.Https }).Count
    $data = [pscustomobject]@{
        Mode         = $mode
        IisSslState  = $state
        EnhancedHttp = $enhancedHttp
        HttpAllowed  = $httpAllowed
        ChecksCrl    = $checksCrl
        UsesPkiCert  = $usesPki
        Roles        = $roleData
    }
    $summary = "Site setting: $mode. $httpsRoles of $($roleData.Count) management and distribution point(s) run on HTTPS."
    $status = 'Pass'
    if (-not $enhancedHttp -and $httpAllowed) {
        $status = 'Fail'
        $summary += ' Plain HTTP client communication is deprecated by Microsoft; turn on Enhanced HTTP or move to HTTPS.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctUpdateBasedClientInstall {
    <#
    .SYNOPSIS
    Reports whether the site publishes the client to WSUS (software update-based client installation).
    .DESCRIPTION
    Check SCT.CLIENT.004.
    READS: SMS_SCI_Component, component SMS_WSUS_CONFIGURATION_MANAGER, property SMSClientDeployment
    (Value1 = Disabled when off).
    DECIDES: Warning when it is on. Pass when it is off. Investigate when the component or the property is
    missing. (Maintainer's decision, 2026-12-07.)
    WHY: with this on, every domain computer that scans against the software update point installs or
    reinstalls the client by itself. It has to be off before clients are removed, or removed clients come back.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctUpdateBasedClientInstall -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    VERIFIED on 2603 for the off state: the value Disabled was compared with the console (box unticked) and
    matched. The value it has when on was not seen, so anything other than Disabled is reported as on.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#BKMK_DeployClientSUP
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLIENT.004'; $name = 'Software update-based client installation is off'; $area = 'Client deployment'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#BKMK_DeployClientSUP'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND ComponentName='SMS_WSUS_CONFIGURATION_MANAGER'" -f $SiteCode))
    $raw = Get-SctSciProperty -Item ($components | Select-Object -First 1) -Name 'SMSClientDeployment' -Slot Value1
    if ($null -eq $raw) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The software update-based client installation setting was not found in the site control data.'
    }
    $enabled = ([string]$raw -ne 'Disabled')
    $data = [pscustomobject]@{ Enabled = $enabled; Setting = [string]$raw }
    if ($enabled) {
        $status = 'Warning'; $summary = 'Software update-based client installation is on. Turn it off before clients are removed, or they are reinstalled.'
    }
    else {
        $status = 'Pass'; $summary = 'Software update-based client installation is off.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctDiscoveryAccount {
    <#
    .SYNOPSIS
    Lists the accounts that Active Directory discovery methods run as.
    .DESCRIPTION
    Check SCT.ACCT.002.
    READS: SMS_SCI_Component rows whose name contains DISCOVERY; their property lists whose name starts with
    "AD Accounts:" (one list per search location; the values are the accounts).
    DECIDES: Warning when any named account is used, listing the accounts. Pass when there is none (discovery
    then runs as the site server's computer account). (Maintainer's decision, 2026-12-07; the same treatment
    as the network access account.)
    WHY: each of these is an Active Directory account the site depends on. They are part of what has to be
    found and retired when the site is decommissioned, and they are often over-privileged.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctDiscoveryAccount -SiteCode CON).Data.Accounts
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. The list name was seen on a live 2603 site. The result holds account
    names: keep saved results out of public places.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.ACCT.002'; $name = 'Active Directory discovery accounts'; $area = 'Accounts'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND ComponentName LIKE '%DISCOVERY%'" -f $SiteCode))
    $rows = @()
    foreach ($component in $components) {
        $lists = @($component.PropLists) | Where-Object { $_ -and ([string]$_.PropertyListName).StartsWith('AD Accounts:') }
        foreach ($list in $lists) {
            foreach ($value in @($list.Values)) {
                if ($value) { $rows += [pscustomobject]@{ Component = [string]$component.ComponentName; Account = [string]$value } }
            }
        }
    }
    $accounts = @($rows | ForEach-Object { $_.Account } | Sort-Object -Unique)
    $data = [pscustomobject]@{ Count = $accounts.Count; Accounts = $accounts; ByComponent = $rows }
    if ($accounts.Count -eq 0) {
        $status = 'Pass'; $summary = 'No discovery method runs as a named account (discovery, where on, uses the site server computer account).'
    }
    else {
        $status = 'Warning'; $summary = "$($accounts.Count) account(s) are used by Active Directory discovery. Keep their rights minimal and retire them at decommission."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctUpdatePointConnection {
    <#
    .SYNOPSIS
    Reports how each software update point connects to WSUS: ports, SSL, and the WSUS database.
    .DESCRIPTION
    Check SCT.SUP.003.
    READS: SMS_SCI_SysResUse rows with RoleName "SMS Software Update Point"; properties SSLWSUS (1 = WSUS
    requires SSL), WSUSIISPort, WSUSIISSSLPort, UseProxy, and DBServerName (Value2; a name that ends in
    MICROSOFT##WID means the Windows Internal Database).
    DECIDES: Warning when any software update point does not use SSL to WSUS. Pass when all do. Info with a
    count of 0 when there is none. (Maintainer's decision, 2026-12-07.)
    WHY: WSUS without SSL lets a device on the network tamper with update metadata; it is a known attack path
    against Configuration Manager. The database type matters for WSUS maintenance while the site still runs.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctUpdatePointConnection -SiteCode CON).Data.Points
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. Property names and values were seen on a live 2603 site with SSL off.
    The database type is reported as a fact and is not judged.
    .LINK
    https://learn.microsoft.com/intune/configmgr/sum/get-started/software-update-point-ssl
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SUP.003'; $name = 'Software update points use SSL to WSUS'; $area = 'Software updates'
    $source = 'https://learn.microsoft.com/intune/configmgr/sum/get-started/software-update-point-ssl'
    $roles = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_SysResUse WHERE SiteCode='{0}' AND RoleName='SMS Software Update Point'" -f $SiteCode))
    $points = @()
    foreach ($role in $roles) {
        $database = [string](Get-SctSciProperty -Item $role -Name 'DBServerName' -Slot Value2)
        $databaseKind = 'SQL Server'
        if (-not $database) { $databaseKind = 'Unknown' }
        elseif ($database -like '*##WID*') { $databaseKind = 'Windows Internal Database' }
        $ssl = Get-SctSciProperty -Item $role -Name 'SSLWSUS'
        $proxy = Get-SctSciProperty -Item $role -Name 'UseProxy'
        $points += [pscustomobject]@{
            Server   = [string]$role.NetworkOSPath -replace '^\\\\', ''
            Ssl      = ($null -ne $ssl -and [int]$ssl -ne 0)
            Port     = Get-SctSciProperty -Item $role -Name 'WSUSIISPort'
            SslPort  = Get-SctSciProperty -Item $role -Name 'WSUSIISSSLPort'
            UseProxy = ($null -ne $proxy -and [int]$proxy -ne 0)
            Database = $databaseKind
        }
    }
    $sslCount = @($points | Where-Object { $_.Ssl }).Count
    $widCount = @($points | Where-Object { $_.Database -eq 'Windows Internal Database' }).Count
    $data = [pscustomobject]@{ Count = $points.Count; WithSsl = $sslCount; OnInternalDatabase = $widCount; Points = $points }
    if ($points.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no software update point.'
    }
    $status = 'Pass'; $advice = ''
    if ($sslCount -lt $points.Count) { $status = 'Warning'; $advice = ' WSUS without SSL lets a device on the network tamper with update metadata.' }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$sslCount of $($points.Count) software update point(s) use SSL to WSUS. $widCount use the Windows Internal Database.$advice"
}

function Test-SctCloudClientSetting {
    <#
    .SYNOPSIS
    Reports the cloud settings in the default client settings: Entra registration, cloud gateway, cloud content.
    .DESCRIPTION
    Check SCT.JOIN.002.
    READS: SMS_SCI_ClientComp, client component "Cloud"; properties AutoAADJoin (automatically register new
    domain-joined Windows devices with Microsoft Entra ID), AllowCMG (clients may use a cloud management
    gateway), AllowCloudDP (clients may use cloud distribution points), AutoMDMEnrollment.
    DECIDES: always Info. Investigate when the component is missing.
    WHY: Entra registration by the client is one of the ways devices become hybrid joined, which co-management
    needs. These are the defaults only: custom client settings deployed to collections can override them and
    are not read by this check.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctCloudClientSetting -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. Property names were seen on a live 2603 site; which console tick box
    each one stands for is taken from its name. Custom client settings are not covered.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings#cloud-services
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.JOIN.002'; $name = 'Cloud services in the default client settings'; $area = 'Identity'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings#cloud-services'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_ClientComp WHERE SiteCode='{0}' AND ClientComponentName='Cloud'" -f $SiteCode))
    $component = $components | Select-Object -First 1
    if (-not $component) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The cloud services client component was not found in the site control data.'
    }
    $on = { param($propertyName) $v = Get-SctSciProperty -Item $component -Name $propertyName; ($null -ne $v -and [int]$v -ne 0) }
    $data = [pscustomobject]@{
        RegisterWithEntra    = (& $on 'AutoAADJoin')
        AllowCloudGateway    = (& $on 'AllowCMG')
        AllowCloudContent    = (& $on 'AllowCloudDP')
        AutoMdmEnrollment    = (& $on 'AutoMDMEnrollment')
    }
    $words = @{ $true = 'on'; $false = 'off' }
    $summary = "Default client settings: register devices with Microsoft Entra ID is $($words[$data.RegisterWithEntra]); " +
        "use of a cloud management gateway is $($words[$data.AllowCloudGateway]); cloud distribution points are $($words[$data.AllowCloudContent]). " +
        'Custom client settings can override these.'
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctMaintenanceTask {
    <#
    .SYNOPSIS
    Lists the site maintenance tasks and which of them are off.
    .DESCRIPTION
    Check SCT.SITE.003.
    READS: SMS_SCI_SQLTask for the site: TaskName, Enabled, DeleteOlderThan, DaysOfWeek.
    DECIDES: always Info, with the number of tasks that are on and the names of those that are off.
    Investigate when no task is returned.
    WHY: the clean-up tasks decide how many stale device records the site keeps. Tasks that are off (for
    example the ones that delete inactive or obsolete client records) explain inflated client counts, which
    matter when the same devices are counted for a migration.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctMaintenanceTask -SiteCode CON).Data.Off
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. A live 2603 site returned 48 tasks. The backup task has its own check,
    SCT.SITE.002. Which tasks should be on is an open decision for the maintainer; several are off by default.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/reference-for-maintenance-tasks
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SITE.003'; $name = 'Site maintenance tasks'; $area = 'Site'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/manage/reference-for-maintenance-tasks'
    $tasks = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT ItemName, TaskName, Enabled, DeleteOlderThan, DaysOfWeek FROM SMS_SCI_SQLTask WHERE SiteCode='{0}'" -f $SiteCode))
    if ($tasks.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'No maintenance task was returned for the site.'
    }
    $rows = @($tasks | ForEach-Object {
            $taskName = [string]$_.TaskName
            if (-not $taskName) { $taskName = [string]$_.ItemName }
            [pscustomobject]@{ Task = $taskName; Enabled = [bool]$_.Enabled; DeleteOlderThanDays = $_.DeleteOlderThan }
        } | Sort-Object Task)
    $off = @($rows | Where-Object { -not $_.Enabled } | ForEach-Object { $_.Task })
    $data = [pscustomobject]@{ Count = $rows.Count; On = ($rows.Count - $off.Count); Off = $off; Tasks = $rows }
    if ($off.Count -eq 0) {
        $summary = "All $($rows.Count) maintenance tasks are on."
    }
    else {
        $summary = "$($rows.Count - $off.Count) of $($rows.Count) maintenance tasks are on. Off: $($off -join '; ')."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctActiveDirectoryPublishing {
    <#
    .SYNOPSIS
    Reports whether the site publishes itself to Active Directory, and the client install properties it publishes.
    .DESCRIPTION
    Check SCT.CLIENT.005.
    READS: SMS_SCI_SiteDefinition for the site, property list "Forest Publishing List" (the forests the site
    publishes to); and SMS_SCI_Component, component SMS_CLIENT_CONFIG_MANAGER, property
    "Advanced Client Command Line" (Value1: the client install properties).
    DECIDES: always Info. Investigate when the site definition is not returned.
    WHY: a site published to Active Directory is found by any client setup that runs without properties, which
    then assigns the device to the site again. The published records (System Management container) are also
    something to remove from AD DS when the site is retired.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctActiveDirectoryPublishing -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. Both names were seen on a live 2603 site that publishes to one forest.
    The result holds forest names: keep saved results out of public places.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties-published-to-active-directory-domain-services
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLIENT.005'; $name = 'Site and client install properties published to AD DS'; $area = 'Client deployment'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties-published-to-active-directory-domain-services'
    $definition = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_SiteDefinition WHERE SiteCode='{0}'" -f $SiteCode)) | Select-Object -First 1
    if (-not $definition) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The site definition was not returned.'
    }
    $forests = @(@($definition.PropLists) | Where-Object { $_ -and $_.PropertyListName -eq 'Forest Publishing List' } |
            ForEach-Object { $_.Values } | Where-Object { $_ } | ForEach-Object { [string]$_ })
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND ComponentName='SMS_CLIENT_CONFIG_MANAGER'" -f $SiteCode))
    $installProperties = [string](Get-SctSciProperty -Item ($components | Select-Object -First 1) -Name 'Advanced Client Command Line' -Slot Value1)
    $data = [pscustomobject]@{ Published = ($forests.Count -gt 0); Forests = $forests; ClientInstallProperties = $installProperties }
    if ($forests.Count -eq 0) {
        $summary = 'The site does not publish to Active Directory.'
    }
    else {
        $summary = "The site publishes to $($forests.Count) Active Directory forest(s). Clients installed without properties find the site there; remove the published records when the site is retired."
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctClientVersion {
    <#
    .SYNOPSIS
    Counts clients by client version.
    .DESCRIPTION
    Check SCT.CLIENT.007.
    READS: SMS_R_System where Client = 1: ClientVersion.
    DECIDES: always Info, with a count per version, most common first.
    WHY: shows how current the installed clients are before they are removed or co-managed. Many versions, or
    versions far behind the site, usually mean client upgrades are not reaching devices.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctClientVersion -SiteCode CON).Data.Versions
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. The property was seen on a live 2603 site. Reads one row per client, so
    it takes longer on a large site. No judgement is made on which versions are too old.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/upgrade/upgrade-clients-for-windows-computers
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.CLIENT.007'; $name = 'Client versions in use'; $area = 'Client deployment'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/upgrade/upgrade-clients-for-windows-computers'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT ResourceId, ClientVersion FROM SMS_R_System WHERE Client = 1')
    $versions = @($rows | Group-Object -Property { [string]$_.ClientVersion } | Sort-Object -Property Count -Descending |
            ForEach-Object { [pscustomobject]@{ Version = $_.Name; Clients = $_.Count } })
    $data = [pscustomobject]@{ Clients = $rows.Count; VersionCount = $versions.Count; Versions = $versions }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No device with a client was returned.'
    }
    $top = $versions | Select-Object -First 1
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($rows.Count) client(s) on $($versions.Count) version(s). Most common: $($top.Version) ($($top.Clients))."
}

function Test-SctHierarchy {
    <#
    .SYNOPSIS
    Lists the sites in the hierarchy: central administration site, primary sites and secondary sites.
    .DESCRIPTION
    Check SCT.INV.001.
    READS: SMS_Site: SiteCode, SiteName, Type (1 = secondary, 2 = primary, 4 = central administration site),
    ReportingSiteCode, Version, ServerName.
    DECIDES: always Info. Investigate when no site is returned.
    WHY: the hierarchy sets the removal order (secondary sites first, then primary sites, then the central
    administration site) and how many servers the project covers.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctHierarchy -SiteCode CON).Data.Sites
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. Seen on a live 2603 site with one primary site only; a hierarchy with a
    central administration site or secondary sites has not been read. The result holds server names.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/deploy/install/uninstall-sites-and-hierarchies
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.INV.001'; $name = 'Sites in the hierarchy'; $area = 'Site inventory'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/deploy/install/uninstall-sites-and-hierarchies'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT SiteCode, SiteName, Type, ReportingSiteCode, Version, ServerName FROM SMS_Site')
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'No site was returned.'
    }
    $typeNames = @{ 1 = 'Secondary site'; 2 = 'Primary site'; 4 = 'Central administration site' }
    $sites = @($rows | ForEach-Object {
            $typeName = "Type $($_.Type)"
            if ($typeNames.ContainsKey([int]$_.Type)) { $typeName = $typeNames[[int]$_.Type] }
            [pscustomobject]@{ SiteCode = [string]$_.SiteCode; Name = [string]$_.SiteName; Type = $typeName; ReportsTo = [string]$_.ReportingSiteCode; Version = [string]$_.Version; Server = [string]$_.ServerName }
        } | Sort-Object Type, SiteCode)
    $counts = @($sites | Group-Object Type | ForEach-Object { "$($_.Count) $($_.Name.ToLower())" })
    $data = [pscustomobject]@{ Count = $sites.Count; Sites = $sites }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($sites.Count) site(s): $($counts -join ', ')."
}

function Test-SctSiteSystemRole {
    <#
    .SYNOPSIS
    Lists every site system server and the roles it holds.
    .DESCRIPTION
    Check SCT.INV.002.
    READS: SMS_SystemResourceList: ServerName, RoleName, SiteCode.
    DECIDES: always Info, one entry per server with its roles. Investigate when nothing is returned.
    WHY: this is the list of servers and roles to remove at decommission, and it shows which features are in
    use (reporting, state migration, endpoint protection, cloud connection points).
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctSiteSystemRole -SiteCode CON).Data.Servers
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. A live 2603 site returned ten roles on one server. Role names are shown
    as the site stores them ("SMS Management Point"), which is not always the console's wording. The result
    holds server names: keep saved results out of public places.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/deploy/install/uninstall-sites-and-hierarchies
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.INV.002'; $name = 'Site systems and their roles'; $area = 'Site inventory'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/deploy/install/uninstall-sites-and-hierarchies'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT ServerName, RoleName, SiteCode FROM SMS_SystemResourceList')
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'No site system role was returned.'
    }
    # Server names come back in mixed case for the same server, so they are grouped without regard to case.
    $servers = @($rows | Group-Object -Property { ([string]$_.ServerName).ToLower() } | Sort-Object Name | ForEach-Object {
            [pscustomobject]@{
                Server   = $_.Name
                SiteCode = [string]($_.Group | Select-Object -First 1).SiteCode
                Roles    = @($_.Group | ForEach-Object { [string]$_.RoleName } | Sort-Object -Unique)
            }
        })
    $roleNames = @($rows | ForEach-Object { [string]$_.RoleName } | Sort-Object -Unique)
    $data = [pscustomobject]@{ ServerCount = $servers.Count; RoleCount = $roleNames.Count; Roles = $roleNames; Servers = $servers }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($servers.Count) site system server(s) holding $($roleNames.Count) different role(s)."
}

function Test-SctProviderAndDatabase {
    <#
    .SYNOPSIS
    Lists the SMS Provider servers and the site database server.
    .DESCRIPTION
    Check SCT.INV.005.
    READS: SMS_SystemResourceList rows with RoleName "SMS Provider" and "SMS SQL Server" (the servers); and
    SMS_SCI_SysResUse for "SMS SQL Server": property list "Databases" (the database name) and properties
    "SQL Server Service Logon Account" and "SQL Server Agent Service Logon Account" (Value2).
    DECIDES: always Info. Investigate when neither role is returned.
    WHY: these are the servers this toolkit connects to and the ones to clean up last. The SQL Server service
    accounts are accounts the site depends on, to find and retire with it.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctProviderAndDatabase -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. All names were seen on a live 2603 site. On that site the database
    list came back as one comma-separated value, which 0.12.0 did not read (the database name stayed empty);
    fixed in 0.12.1. The result holds server and account names: keep saved results out of public places.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/plan-for-the-sms-provider
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.INV.005'; $name = 'SMS Providers and site database server'; $area = 'Site inventory'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/plan-for-the-sms-provider'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT ServerName, RoleName, SiteCode FROM SMS_SystemResourceList WHERE RoleName='SMS Provider' OR RoleName='SMS SQL Server'")
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'Neither an SMS Provider nor a site database server was returned.'
    }
    $providers = @($rows | Where-Object { $_.RoleName -eq 'SMS Provider' } | ForEach-Object { ([string]$_.ServerName).ToLower() } | Sort-Object -Unique)
    $databaseServers = @($rows | Where-Object { $_.RoleName -eq 'SMS SQL Server' } | ForEach-Object { ([string]$_.ServerName).ToLower() } | Sort-Object -Unique)
    $sqlRoles = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_SysResUse WHERE SiteCode='{0}' AND RoleName='SMS SQL Server'" -f $SiteCode))
    $sqlRole = $sqlRoles | Select-Object -First 1
    $databaseName = $null
    if ($sqlRole) {
        # The list reads: "SMS Database", <server>, <database name>. A live 2603 site returns it as ONE value
        # with commas inside ("SMS Database, server, name"), so the values are joined and split again; that
        # reads both shapes.
        $values = @(@($sqlRole.PropLists) | Where-Object { $_ -and $_.PropertyListName -eq 'Databases' } | ForEach-Object { $_.Values })
        $parts = @((($values | ForEach-Object { [string]$_ }) -join ',') -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        if ($parts.Count -ge 3) { $databaseName = $parts[2] }
    }
    $accounts = @(@('SQL Server Service Logon Account', 'SQL Server Agent Service Logon Account') |
            ForEach-Object { [string](Get-SctSciProperty -Item $sqlRole -Name $_ -Slot Value2) } | Where-Object { $_ } | Sort-Object -Unique)
    $data = [pscustomobject]@{
        Providers          = $providers
        DatabaseServers    = $databaseServers
        DatabaseName       = $databaseName
        SqlServiceAccounts = $accounts
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($providers.Count) SMS Provider server(s), $($databaseServers.Count) site database server(s), $($accounts.Count) SQL Server service account(s)."
}

function Test-SctCollection {
    <#
    .SYNOPSIS
    Counts collections by kind and how many carry maintenance windows.
    .DESCRIPTION
    Check SCT.REPL.007.
    READS: SMS_Collection: CollectionID, CollectionType (1 = user, 2 = device), IsBuiltIn, ServiceWindowsCount,
    MemberCount.
    DECIDES: always Info. Investigate when no collection is returned.
    WHY: collections that target deployments become Microsoft Entra groups, and maintenance windows have no
    one-to-one equivalent in Intune, so each needs a decision. Built-in collections are counted apart because
    they are not work.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctCollection -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. All five properties were returned by a query on a live 2603 site that has
    only the ten built-in collections. Query rules are not read (the rules are a lazy property and would need
    one read per collection).
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/use-maintenance-windows
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.007'; $name = 'Collections and maintenance windows'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/use-maintenance-windows'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT CollectionID, Name, CollectionType, IsBuiltIn, ServiceWindowsCount, MemberCount FROM SMS_Collection')
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'No collection was returned.'
    }
    $own = @($rows | Where-Object { -not $_.IsBuiltIn })
    $withWindows = @($own | Where-Object { $_.ServiceWindowsCount -and [int]$_.ServiceWindowsCount -gt 0 })
    $windowTotal = 0
    foreach ($collection in $withWindows) { $windowTotal += [int]$collection.ServiceWindowsCount }
    $data = [pscustomobject]@{
        Total                  = $rows.Count
        BuiltIn                = ($rows.Count - $own.Count)
        DeviceCollections      = @($own | Where-Object { [int]$_.CollectionType -eq 2 }).Count
        UserCollections        = @($own | Where-Object { [int]$_.CollectionType -eq 1 }).Count
        EmptyCollections       = @($own | Where-Object { [int]$_.MemberCount -eq 0 }).Count
        WithMaintenanceWindows = $withWindows.Count
        MaintenanceWindows     = $windowTotal
        CollectionsWithWindows = @($withWindows | ForEach-Object { [string]$_.Name } | Sort-Object)
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary ("$($own.Count) collection(s) of your own ($($data.DeviceCollections) device, $($data.UserCollections) user; $($data.EmptyCollections) empty), " +
            "not counting $($data.BuiltIn) built in. $($withWindows.Count) carry $($data.MaintenanceWindows) maintenance window(s).")
}

function Test-SctClientSetting {
    <#
    .SYNOPSIS
    Counts the custom client settings and how many are deployed.
    .DESCRIPTION
    Check SCT.REPL.008.
    READS: SMS_ClientSettings: Name, Type (1 = device, 2 = user), Priority, Enabled, AssignmentCount. The default
    client settings are not a row of this class.
    DECIDES: always Info, with a count of 0 when there are none.
    WHY: every custom client setting is a decision someone made for a group of devices. Each one needs an
    owner in Intune or a decision to drop it.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctClientSetting -SiteCode CON).Data.Settings
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The class and property names were read from a live 2603 site, but that site has no custom
    client settings, so no row has been seen. What each setting contains is not read.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.008'; $name = 'Custom client settings'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT SettingsID, Name, Type, Priority, Enabled, AssignmentCount FROM SMS_ClientSettings')
    $kinds = @{ 1 = 'Device'; 2 = 'User' }
    $settings = @($rows | Sort-Object Priority | ForEach-Object {
            $kind = "Type $($_.Type)"
            if ($kinds.ContainsKey([int]$_.Type)) { $kind = $kinds[[int]$_.Type] }
            [pscustomobject]@{ Name = [string]$_.Name; Kind = $kind; Priority = $_.Priority; Deployments = [int]$_.AssignmentCount }
        })
    $deployed = @($settings | Where-Object { $_.Deployments -gt 0 }).Count
    $data = [pscustomobject]@{ Count = $settings.Count; Deployed = $deployed; Settings = $settings }
    if ($settings.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No custom client settings. Only the default client settings apply.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($settings.Count) custom client setting(s), $deployed deployed to a collection."
}

function Test-SctConfigurationBaseline {
    <#
    .SYNOPSIS
    Counts configuration baselines and how many are deployed.
    .DESCRIPTION
    Check SCT.REPL.004.
    READS: SMS_ConfigurationBaselineInfo: LocalizedDisplayName, IsAssigned, IsEnabled, AssignedCount.
    DECIDES: always Info, with a count of 0 when there are none.
    WHY: baselines that are deployed keep checking, and some keep changing, settings on devices. Each needs an
    Intune compliance policy, configuration profile or remediation, or a decision to drop it.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctConfigurationBaseline -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The class and property names were read from a live 2603 site, but that site has no baseline,
    so no row has been seen. Whether a deployment remediates is on the deployment, not on the baseline, and is
    not read yet.
    .LINK
    https://learn.microsoft.com/intune/configmgr/compliance/deploy-use/create-configuration-baselines
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.004'; $name = 'Configuration baselines to replace'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/compliance/deploy-use/create-configuration-baselines'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT CI_ID, LocalizedDisplayName, IsAssigned, IsEnabled, AssignedCount FROM SMS_ConfigurationBaselineInfo')
    $deployed = @($rows | Where-Object { $_.IsAssigned })
    $data = [pscustomobject]@{
        Count         = $rows.Count
        Deployed      = $deployed.Count
        DeployedNames = @($deployed | ForEach-Object { [string]$_.LocalizedDisplayName } | Sort-Object)
    }
    if ($rows.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No configuration baseline.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($rows.Count) configuration baseline(s), $($deployed.Count) deployed."
}

function Test-SctOsDeploymentContent {
    <#
    .SYNOPSIS
    Counts boot images, operating system images and driver packages.
    .DESCRIPTION
    Check SCT.REPL.011.
    READS: SMS_BootImagePackage, SMS_ImagePackage, SMS_OperatingSystemInstallPackage and SMS_DriverPackage
    (whole objects: naming properties fails on SMS_BootImagePackage).
    DECIDES: always Info with the four counts. The two boot images Configuration Manager creates at setup
    are shown apart.
    WHY: none of these carry over. They go away with operating system deployment and are listed so the size of
    what is being retired is on record.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctOsDeploymentContent -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. Boot images were read on a live 2603 site (two, both created at setup);
    that site has no operating system image, upgrade package or driver package, so those three reads returned
    no row there. A setup boot image is recognised by DefaultImage being true.
    .LINK
    https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.011'; $name = 'Boot images, operating system images and driver packages'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images'
    $read = {
        param($class)
        Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query "SELECT * FROM $class"
    }
    # @( ) on each call: a script block hands back one row as a bare object, which has no Count under strict mode.
    $boot = @(& $read 'SMS_BootImagePackage')
    $defaultBoot = @($boot | Where-Object { $_.DefaultImage })
    $images = @(& $read 'SMS_ImagePackage')
    $upgrades = @(& $read 'SMS_OperatingSystemInstallPackage')
    $drivers = @(& $read 'SMS_DriverPackage')
    $data = [pscustomobject]@{
        BootImages               = $boot.Count
        BootImagesMadeBySetup    = $defaultBoot.Count
        OperatingSystemImages    = $images.Count
        OperatingSystemUpgrades  = $upgrades.Count
        DriverPackages           = $drivers.Count
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary ("$($boot.Count) boot image(s) ($($defaultBoot.Count) made by setup), $($images.Count) operating system image(s), " +
            "$($upgrades.Count) operating system upgrade package(s), $($drivers.Count) driver package(s).")
}

function Test-SctEntraConnection {
    <#
    .SYNOPSIS
    Counts the Microsoft Entra tenants, app registrations and cloud services connected to the site.
    .DESCRIPTION
    Check SCT.CLOUD.003.
    READS: SMS_AAD_Tenant_Ex (ID), SMS_AAD_Application_Ex (ID, IsClientApp, SecretKeyExpiry) and
    SMS_Azure_CloudService (ID, ServiceType). No tenant Id, application Id or secret is read.
    DECIDES: always Info with the three counts and the number of app registrations whose secret has expired.
    WHY: app registrations and their secrets stay behind in the tenant after the site is gone, and tenant
    connections have to be removed in order. An expired secret also means a cloud feature has already stopped.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER AsOf
    Date to judge secret expiry against. Default: today. Exists so tests give the same answer on any day.
    .EXAMPLE
    (Test-SctEntraConnection -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The class and property names were read from a live 2603 site with no tenant connected, so no
    row has been seen; it needs a site with a tenant. What the ServiceType numbers stand for is not known.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/azure-services-wizard
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [datetime] $AsOf = (Get-Date)
    )
    $id = 'SCT.CLOUD.003'; $name = 'Microsoft Entra tenants and app registrations connected to the site'; $area = 'Cloud attach'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/azure-services-wizard'
    $tenants = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query 'SELECT ID FROM SMS_AAD_Tenant_Ex')
    $apps = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query 'SELECT ID, IsClientApp, SecretKeyExpiry FROM SMS_AAD_Application_Ex')
    $services = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query 'SELECT ID, ServiceType FROM SMS_Azure_CloudService')
    $expired = @($apps | Where-Object { $_.SecretKeyExpiry -and ([datetime]$_.SecretKeyExpiry) -lt $AsOf }).Count
    $data = [pscustomobject]@{
        Tenants          = $tenants.Count
        AppRegistrations = $apps.Count
        ExpiredSecrets   = $expired
        CloudServices    = $services.Count
        ServiceTypes     = @($services | ForEach-Object { $_.ServiceType } | Sort-Object -Unique)
    }
    if ($tenants.Count -eq 0 -and $apps.Count -eq 0 -and $services.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No Microsoft Entra tenant, app registration or cloud service is connected to the site.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($tenants.Count) tenant(s), $($apps.Count) app registration(s) ($expired with an expired secret), $($services.Count) cloud service(s) configured. Remove the app registrations from the tenant when the site is retired."
}

function Test-SctDistributionPoint {
    <#
    .SYNOPSIS
    Counts distribution points and how many are PXE-enabled, pull or internet-facing.
    .DESCRIPTION
    Check SCT.INV.003.
    READS: SMS_DistributionPointInfo (whole objects): ServerName, IsPXE, SupportUnknownMachines, IsPullDP,
    IsPeerDP, InternetFacing. The PXE password that the class also carries is never put in the result.
    DECIDES: always Info. A count of 0 when the site has no distribution point.
    WHY: distribution points and PXE have no equivalent in Intune; every one is a server to retire and, where
    PXE is on, a build process to replace. PXE that answers unknown computers is also a security point
    (see SCT.SEC.001 for the password).
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctDistributionPoint -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The class and its property names were read from a live 2603 site, but no row of it has been
    seen (the snapshot tool failed to count it). Content size is not read yet. The result holds server names.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_distributionpointinfo-server-wmi-class
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.INV.003'; $name = 'Distribution points and PXE'; $area = 'Site inventory'
    $source = 'https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_distributionpointinfo-server-wmi-class'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query 'SELECT * FROM SMS_DistributionPointInfo')
    $points = @($rows | ForEach-Object {
            [pscustomobject]@{
                Server                  = ([string]$_.ServerName).ToLower()
                Pxe                     = [bool]$_.IsPXE
                AnswersUnknownComputers = [bool]$_.SupportUnknownMachines
                PullDistributionPoint   = [bool]$_.IsPullDP
                InternetFacing          = [bool]$_.InternetFacing
            }
        } | Sort-Object Server)
    $data = [pscustomobject]@{
        Count                   = $points.Count
        Pxe                     = @($points | Where-Object { $_.Pxe }).Count
        AnswersUnknownComputers = @($points | Where-Object { $_.AnswersUnknownComputers }).Count
        PullDistributionPoints  = @($points | Where-Object { $_.PullDistributionPoint }).Count
        InternetFacing          = @($points | Where-Object { $_.InternetFacing }).Count
        Points                  = $points
    }
    if ($points.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'No distribution point was returned.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($points.Count) distribution point(s): $($data.Pxe) with PXE ($($data.AnswersUnknownComputers) answering unknown computers), $($data.PullDistributionPoints) pull, $($data.InternetFacing) internet-facing."
}

function Test-SctThirdPartyUpdateCatalog {
    <#
    .SYNOPSIS
    Reports whether third-party software update catalogs are in use.
    .DESCRIPTION
    Check SCT.REPL.006.
    READS: SMS_SCI_Component, component SMS_WSUS_SYNC_MANAGER, property EnableThirdPartyUpdates (1 = the site
    is set up for third-party updates); and SMS_ISVCatalogs (the number of catalogs known to the site,
    including the partner catalogs Configuration Manager lists by default).
    DECIDES: always Info.
    WHY: third-party updates published through the site stop when the site goes. They need a replacement
    product, and devices that trusted the site's signing certificate keep that trust until it is removed.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctThirdPartyUpdateCatalog -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The property was seen (value 0) on a live 2603 site; the catalog class exists there but its
    rows and properties have not been seen, so the check only counts rows and cannot yet tell a subscribed
    catalog from a listed one. A read of the catalog class that fails is reported in the summary, not as a failure.
    .LINK
    https://learn.microsoft.com/intune/configmgr/sum/deploy-use/third-party-software-updates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.006'; $name = 'Third-party software update catalogs'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/sum/deploy-use/third-party-software-updates'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND ComponentName='SMS_WSUS_SYNC_MANAGER'" -f $SiteCode))
    $raw = Get-SctSciProperty -Item ($components | Select-Object -First 1) -Name 'EnableThirdPartyUpdates'
    $enabled = $null
    if ($null -ne $raw) { $enabled = ([int]$raw -ne 0) }
    # The catalog class is unproven; if it cannot be read, say so and still report the setting.
    $catalogCount = $null
    try {
        $catalogCount = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query 'SELECT * FROM SMS_ISVCatalogs').Count
    }
    catch { $catalogCount = $null }
    $data = [pscustomobject]@{ Enabled = $enabled; CatalogsListed = $catalogCount }
    if ($null -eq $enabled) { $summary = 'The third-party updates setting was not found (the site may have no software update point).' }
    elseif ($enabled) { $summary = 'Third-party software updates are enabled on the site. They need a replacement before the site is retired.' }
    else { $summary = 'Third-party software updates are not enabled on the site.' }
    if ($null -eq $catalogCount) { $summary += ' The list of catalogs could not be read.' }
    else { $summary += " $catalogCount catalog(s) are listed." }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctRunScript {
    <#
    .SYNOPSIS
    Counts the scripts in the Run Scripts library and how many are approved.
    .DESCRIPTION
    Check SCT.REPL.013.
    READS: SMS_Scripts: ScriptName, ApprovalState, Author. Built-in rows (author "Microsoft", or the CMPivot script)
    are counted apart from the site's own.
    DECIDES: always Info. A count of 0 when the library holds no script of the site's own.
    WHY: Run Scripts is how many teams do on-demand fixes. Each script people still rely on needs a new home in
    Intune (a platform script or a Remediation run on demand) before the site is retired.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctRunScript -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The class name SMS_Scripts was confirmed on a live 2603 site (SMS_Script is not a class there);
    no row and no property of it has been seen. The approval numbers used (0 = waiting, 1 = declined,
    3 = approved) and the way built-in rows are recognised are assumptions. The result holds script names.
    .LINK
    https://learn.microsoft.com/intune/configmgr/apps/deploy-use/create-deploy-scripts
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.013'; $name = 'Scripts in the Run Scripts library'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/apps/deploy-use/create-deploy-scripts'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query 'SELECT * FROM SMS_Scripts')
    $own = New-Object System.Collections.Generic.List[object]
    $builtIn = 0
    foreach ($row in $rows) {
        $scriptName = [string](Get-SctRowValue -Row $row -Name 'ScriptName')
        $author = [string](Get-SctRowValue -Row $row -Name 'Author')
        if ($author -eq 'Microsoft' -or $scriptName -eq 'CMPivot') { $builtIn++; continue }
        $own.Add([pscustomobject]@{ Name = $scriptName; ApprovalState = (Get-SctRowValue -Row $row -Name 'ApprovalState') })
    }
    $list = $own.ToArray()
    $approved = @($list | Where-Object { "$($_.ApprovalState)" -eq '3' }).Count
    $data = [pscustomobject]@{ Count = $list.Count; Approved = $approved; BuiltIn = $builtIn; Scripts = $list }
    if ($list.Count -eq 0) { $summary = 'The Run Scripts library holds no script of the site''s own.' }
    else { $summary = "$($list.Count) script(s) in the Run Scripts library, $approved approved. Each one still in use needs a new home before the site is retired." }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data -Summary $summary
}

function Test-SctAntimalwarePolicy {
    <#
    .SYNOPSIS
    Counts custom antimalware policies and reports whether the site has an Endpoint Protection point.
    .DESCRIPTION
    Check SCT.REPL.009.
    READS: SMS_AntimalwareSettings (custom policies): Name, Priority, AssignmentCount; and
    SMS_SystemResourceList for the role "SMS Endpoint Protection Point". The default antimalware policy is not
    a row of the first class.
    DECIDES: always Info.
    WHY: antimalware policies have to exist as Intune endpoint security policies before the Endpoint
    Protection workload is moved, or devices fall back to defaults.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctAntimalwarePolicy -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The class and property names were read from a live 2603 site that has no Endpoint Protection
    point and, as far as the snapshot shows, no custom policy, so no row has been seen. The role name is taken
    from the component list of that site.
    .LINK
    https://learn.microsoft.com/intune/configmgr/protect/deploy-use/endpoint-antimalware-policies
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.REPL.009'; $name = 'Endpoint Protection and antimalware policies'; $area = 'Content to replace'
    $source = 'https://learn.microsoft.com/intune/configmgr/protect/deploy-use/endpoint-antimalware-policies'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT SettingsID, Name, Priority, AssignmentCount FROM SMS_AntimalwareSettings')
    $roles = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT ServerName, RoleName FROM SMS_SystemResourceList WHERE RoleName='SMS Endpoint Protection Point'")
    $policies = @($rows | Sort-Object Priority | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Name; Priority = $_.Priority; Deployments = [int]$_.AssignmentCount } })
    $deployed = @($policies | Where-Object { $_.Deployments -gt 0 }).Count
    $data = [pscustomobject]@{ EndpointProtectionPoint = ($roles.Count -gt 0); CustomPolicies = $policies.Count; Deployed = $deployed; Policies = $policies }
    $roleText = 'The site has no Endpoint Protection point.'
    if ($roles.Count -gt 0) { $roleText = 'The site has an Endpoint Protection point.' }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$roleText $($policies.Count) custom antimalware policy(ies), $deployed deployed."
}

function Test-SctSigningAndEncryption {
    <#
    .SYNOPSIS
    Reports the site's signing and encryption settings and how new computers are approved.
    .DESCRIPTION
    Check SCT.SEC.005.
    READS: SMS_SCI_Component. From component SMS_SITE_COMPONENT_MANAGER: "Enforce Message Signing" (1 = clients
    must sign what they send), "Enforce Enhanced Hash Algorithm" (1 = SHA-256 required), "Auto Approval" (the
    client approval method). From component SMS_POLICY_PROVIDER: "Use Encryption" (1 = inventory and state
    messages are encrypted).
    DECIDES: Warning when signing, SHA-256 or encryption is found and off. Pass otherwise. The approval method
    is reported as a fact and not judged. Investigate when the site component manager is not returned.
    (Maintainer's decision, 2026-12-07. Encryption is off by default in the product, so expect this warning
    on most sites.)
    WHY: these settings decide how well client traffic is protected while the site still runs, and they are
    standard items in a security review of a site that will stay in service through a long migration.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctSigningAndEncryption -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. The four property names and their values were seen on a live 2603 site
    (signing 1, SHA-256 1, encryption 0, approval 1). Which console option each approval number stands for
    (taken here as 0 = manual, 1 = computers in trusted domains, 2 = all computers) is an assumption until
    compared with Hierarchy Settings > Client Approval and Conflicting Records.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/plan-design/security/plan-for-security#signing-and-encryption
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SEC.005'; $name = 'Signing and encryption are required'; $area = 'Security'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/plan-design/security/plan-for-security#signing-and-encryption'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_Component WHERE SiteCode='{0}' AND (ComponentName='SMS_SITE_COMPONENT_MANAGER' OR ComponentName='SMS_POLICY_PROVIDER')" -f $SiteCode))
    $manager = $components | Where-Object { $_.ComponentName -eq 'SMS_SITE_COMPONENT_MANAGER' } | Select-Object -First 1
    $policy = $components | Where-Object { $_.ComponentName -eq 'SMS_POLICY_PROVIDER' } | Select-Object -First 1
    if (-not $manager) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The site component manager settings were not found in the site control data.'
    }
    # $null stays $null: "not found" must not read as "off".
    $asBool = { param($value) if ($null -eq $value) { $null } else { ([int]$value -ne 0) } }
    $approval = Get-SctSciProperty -Item $manager -Name 'Auto Approval'
    $approvalText = 'Unknown'
    $approvalNames = @{ 0 = 'Manual'; 1 = 'Computers in trusted domains'; 2 = 'All computers' }
    if ($null -ne $approval -and $approvalNames.ContainsKey([int]$approval)) { $approvalText = $approvalNames[[int]$approval] }
    $data = [pscustomobject]@{
        RequireSigning      = (& $asBool (Get-SctSciProperty -Item $manager -Name 'Enforce Message Signing'))
        RequireSha256       = (& $asBool (Get-SctSciProperty -Item $manager -Name 'Enforce Enhanced Hash Algorithm'))
        UseEncryption       = (& $asBool (Get-SctSciProperty -Item $policy -Name 'Use Encryption'))
        ClientApproval      = $approvalText
        ClientApprovalValue = $approval
    }
    $word = { param($value) if ($null -eq $value) { 'not found' } elseif ($value) { 'on' } else { 'off' } }
    # Only an explicit "off" warns; a setting that was not found does not.
    $status = 'Pass'
    if ($data.RequireSigning -eq $false -or $data.RequireSha256 -eq $false -or $data.UseEncryption -eq $false) { $status = 'Warning' }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "Require signing: $(& $word $data.RequireSigning). Require SHA-256: $(& $word $data.RequireSha256). Use encryption: $(& $word $data.UseEncryption). Client approval: $approvalText."
}

function Test-SctUpdateClientSetting {
    <#
    .SYNOPSIS
    Reports the software update switches in the default client settings.
    .DESCRIPTION
    Check SCT.SUP.004.
    READS: SMS_SCI_ClientComp, client component "Software Updates": Flags (not 0 = software updates enabled on
    clients), and properties WUfBEnabled, O365Management (the site manages Microsoft 365 Apps updates) and
    EnableThirdPartyUpdates.
    DECIDES: always Info. Investigate when the component is missing.
    WHY: each switch that is on is something the site does for devices today and something Intune has to take
    over: update rings for Windows, an update channel policy for Microsoft 365 Apps, and a replacement for
    third-party updates. These are the defaults only; custom client settings can override them.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctUpdateClientSetting -SiteCode CON).Data
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED against the console. The property names were seen on a live 2603 site with all three off and
    Flags = 1. That Flags 1 means "enabled" and 0 "disabled" is an assumption taken from the pattern across
    client components; the on value of each property has not been seen. Custom client settings are not read.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings#software-updates
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SUP.004'; $name = 'Software updates in the default client settings'; $area = 'Software updates'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings#software-updates'
    $components = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query ("SELECT * FROM SMS_SCI_ClientComp WHERE SiteCode='{0}' AND ClientComponentName='Software Updates'" -f $SiteCode))
    $component = $components | Select-Object -First 1
    if (-not $component) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'The software updates client component was not found in the site control data.'
    }
    $on = { param($propertyName) $v = Get-SctSciProperty -Item $component -Name $propertyName; ($null -ne $v -and [int]$v -ne 0) }
    $data = [pscustomobject]@{
        Enabled                = ([int]$component.Flags -ne 0)
        Flags                  = $component.Flags
        WindowsUpdatePolicies  = (& $on 'WUfBEnabled')
        Microsoft365AppUpdates = (& $on 'O365Management')
        ThirdPartyUpdates      = (& $on 'EnableThirdPartyUpdates')
    }
    $words = @{ $true = 'on'; $false = 'off' }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary ("Default client settings: software updates on clients $($words[$data.Enabled]); Microsoft 365 Apps updates managed by the site $($words[$data.Microsoft365AppUpdates]); " +
            "third-party updates $($words[$data.ThirdPartyUpdates]); Windows Update client policies $($words[$data.WindowsUpdatePolicies]). Custom client settings can override these.")
}

function Test-SctReportingPoint {
    <#
    .SYNOPSIS
    Reports whether the site has a reporting services point.
    .DESCRIPTION
    Check SCT.INV.007.
    READS: SMS_SystemResourceList rows with RoleName "SMS SRS Reporting Point".
    DECIDES: always Info, naming the servers. A count of 0 when there is none.
    WHY: reports that people wrote themselves live in SQL Server Reporting Services, are not part of the site
    backup, and do not carry over to Intune. Where a reporting point exists, someone has to list the custom
    reports and decide what replaces them.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Test-SctReportingPoint -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    NOT VERIFIED. The role name is taken from the component list of a live 2603 site that has no reporting
    point installed, so no row has been seen. The check cannot count custom reports: they are not in the SMS
    Provider. The result holds server names.
    .LINK
    https://learn.microsoft.com/intune/configmgr/core/servers/manage/introduction-to-reporting
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.INV.007'; $name = 'Reporting services point and custom reports'; $area = 'Site inventory'
    $source = 'https://learn.microsoft.com/intune/configmgr/core/servers/manage/introduction-to-reporting'
    $rows = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query "SELECT ServerName, RoleName, SiteCode FROM SMS_SystemResourceList WHERE RoleName='SMS SRS Reporting Point'")
    $servers = @($rows | ForEach-Object { ([string]$_.ServerName).ToLower() } | Sort-Object -Unique)
    $data = [pscustomobject]@{ Count = $servers.Count; Servers = $servers }
    if ($servers.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
            -Summary 'The site has no reporting services point.'
    }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($servers.Count) reporting services point(s). Custom reports are not in the site backup and do not carry over; list them in SQL Server Reporting Services."
}

function Test-SctAccess {
    <#
    .SYNOPSIS
    Tests, once, what the current account can read beyond the SMS Provider.
    .DESCRIPTION
    Some checks need more than a Configuration Manager role: they read Windows itself on the site server.
    This function tries one harmless read of each kind and reports what worked, so the run can warn up front
    and skip the checks that cannot work, instead of failing one by one or stopping.

    Returns one object: SiteServer, ServerWmi (true or false) and ServerWmiReason (the error text when false).
    How other tools handle this was looked at first; see "what to do when a check lacks access" in
    docs/05-decisions.md.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost.
    .PARAMETER CimSession
    An existing CIM session to that server.
    .EXAMPLE
    Test-SctAccess -SiteServer cm01.contoso.com
    #>
    [CmdletBinding()]
    param(
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $serverWmi = $true; $reason = $null
    try {
        # The smallest possible read of Windows management data. If this is refused, every ServerWmi check is.
        [void]@(Get-SctCimData -Namespace 'root\cimv2' -SiteServer $SiteServer -CimSession $CimSession `
                -Query 'SELECT Caption FROM Win32_OperatingSystem')
    }
    catch {
        $serverWmi = $false; $reason = $_.Exception.Message
    }
    [pscustomobject]@{ SiteServer = $SiteServer; ServerWmi = $serverWmi; ServerWmiReason = $reason }
}

function Test-SctSiteServerDisk {
    <#
    .SYNOPSIS
    Reports fixed disks on the site server that are low on free space.
    .DESCRIPTION
    Check SCT.SRV.001. Needs ServerWmi access (see Test-SctAccess); returns Investigate with the reason without it.
    READS: Win32_LogicalDisk where DriveType = 3 (fixed disks) in root\cimv2 on the site server.
    DECIDES: Fail when any disk has less than -FailPercent free. Warning when any has less than -WarnPercent free. Pass otherwise. Investigate when Windows on the server cannot be read.
    WHY: a full disk stops the site: inboxes back up, content cannot be distributed, the database stops growing. Every community health tool looked at checks this first.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .PARAMETER WarnPercent
    Free space below this is a Warning. Default 20: this toolkit's default, not a Microsoft limit.
    .PARAMETER FailPercent
    Free space below this is a Fail. Default 10: this toolkit's default.
    .EXAMPLE
    Test-SctSiteServerDisk -SiteCode CON
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    Covers only the server named in -SiteServer, not every site system. Drive letters are returned in Data.
    .LINK
    https://learn.microsoft.com/windows/win32/cimwin32prov/win32-logicaldisk
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [double] $WarnPercent = 20,
        [double] $FailPercent = 10
    )
    $id = 'SCT.SRV.001'; $name = 'Site server disks have free space'; $area = 'Site server'
    $source = 'https://learn.microsoft.com/windows/win32/cimwin32prov/win32-logicaldisk'
    try {
        $disks = @(Get-SctCimData -Namespace 'root\cimv2' -SiteServer $SiteServer -CimSession $CimSession `
                -Query 'SELECT DeviceID, Size, FreeSpace FROM Win32_LogicalDisk WHERE DriveType = 3')
    }
    catch {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary ("Could not run: Windows on the site server could not be read. {0}" -f $_.Exception.Message)
    }
    $data = @(foreach ($disk in $disks) {
            if ([double]$disk.Size -le 0) { continue }   # a disk with no size (empty card reader) says nothing
            [pscustomobject]@{
                Drive       = [string]$disk.DeviceID
                SizeGB      = [math]::Round([double]$disk.Size / 1GB, 1)
                FreeGB      = [math]::Round([double]$disk.FreeSpace / 1GB, 1)
                FreePercent = [math]::Round(100 * [double]$disk.FreeSpace / [double]$disk.Size, 1)
            }
        })
    if ($data.Count -eq 0) {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary 'No fixed disks were returned for the site server.'
    }
    $lowest = $data | Sort-Object FreePercent | Select-Object -First 1
    $failing = @($data | Where-Object { $_.FreePercent -lt $FailPercent }).Count
    $warning = @($data | Where-Object { $_.FreePercent -lt $WarnPercent }).Count
    if ($failing -gt 0) { $status = 'Fail' } elseif ($warning -gt 0) { $status = 'Warning' } else { $status = 'Pass' }
    New-SctResult -Id $id -Name $name -Area $area -Status $status -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($data.Count) fixed disks. Least free: $($lowest.Drive) with $($lowest.FreePercent)% ($($lowest.FreeGB) GB). Limits: warning below $WarnPercent%, fail below $FailPercent%."
}

function Test-SctSiteServerAdministrator {
    <#
    .SYNOPSIS
    Lists the members of the local Administrators group on the site server.
    .DESCRIPTION
    Check SCT.SRV.002. Needs ServerWmi access (see Test-SctAccess); returns Investigate with the reason without it.
    READS: Win32_Group with SID S-1-5-32-544 (the built-in Administrators group, whatever its name is in the server's language), then Win32_GroupUser for its members, in root\cimv2 on the site server.
    DECIDES: always Info, with the number of members and their names in Data. Investigate when Windows on the server cannot be read.
    WHY: a local administrator of the site server can take over the whole hierarchy and every device it manages. Misconfiguration Manager treats the site server as a top-tier asset for that reason. The list is what has to be reviewed. Idea from Misconfiguration Manager; no code copied.
    .PARAMETER SiteCode
    Three-character site code, for example CON. Invoke-SctAssessment finds it for you.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    (Test-SctSiteServerAdministrator -SiteCode CON).Data.Members
    .OUTPUTS
    One SccmToolkit.Result row. See New-SctResult for the properties.
    .NOTES
    Members of nested groups are not expanded: a domain group counts as one member.
    Data holds account names. Keep results out of public places.
    NOT VERIFIED: how long Win32_GroupUser takes on a server in a very large domain.
    .LINK
    https://learn.microsoft.com/windows/win32/cimwin32prov/win32-groupuser
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession
    )
    $id = 'SCT.SRV.002'; $name = 'Local administrators of the site server'; $area = 'Site server'
    $source = 'https://learn.microsoft.com/windows/win32/cimwin32prov/win32-groupuser'
    try {
        $group = @(Get-SctCimData -Namespace 'root\cimv2' -SiteServer $SiteServer -CimSession $CimSession `
                -Query "SELECT Domain, Name FROM Win32_Group WHERE SID = 'S-1-5-32-544' AND LocalAccount = TRUE") | Select-Object -First 1
        if (-not $group) {
            return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
                -Summary 'The built-in Administrators group was not returned for the site server.'
        }
        # Win32_GroupUser links a group to its members. The group is named by its own key, quoted inside the query.
        $query = 'SELECT PartComponent FROM Win32_GroupUser WHERE GroupComponent="Win32_Group.Domain=''{0}'',Name=''{1}''"' -f $group.Domain, $group.Name
        $links = @(Get-SctCimData -Namespace 'root\cimv2' -SiteServer $SiteServer -CimSession $CimSession -Query $query)
    }
    catch {
        return New-SctResult -Id $id -Name $name -Area $area -Status Investigate -SiteCode $SiteCode -Source $source `
            -Summary ("Could not run: Windows on the site server could not be read. {0}" -f $_.Exception.Message)
    }
    # A member comes back as an object reference; its Domain and Name are properties of that reference.
    $members = @(foreach ($link in $links) {
            $part = $link.PartComponent
            if ($null -eq $part) { continue }
            $domain = [string](Get-SctRowValue -Row $part -Name 'Domain'); $account = [string](Get-SctRowValue -Row $part -Name 'Name')
            if ($account) { ('{0}\{1}' -f $domain, $account).TrimStart('\') } else { [string]$part }
        }) | Sort-Object -Unique
    $members = @($members)
    $data = [pscustomobject]@{ Count = $members.Count; Members = $members }
    New-SctResult -Id $id -Name $name -Area $area -Status Info -SiteCode $SiteCode -Source $source -Data $data `
        -Summary "$($members.Count) members in the local Administrators group of the site server. Each one can take over the site; review the list."
}

function Invoke-SctAssessment {
    <#
    .SYNOPSIS
    Runs every check against one site and returns one result row per check.
    .DESCRIPTION
    The main command. Finds the site code if you do not give one, then runs each row of the check table in
    order. A check that throws (no access, class missing, server unreachable) does not stop the run: it becomes
    a row with Status Investigate and the message in Summary.

    A few checks need more than the SMS Provider (see Get-SctCheck, column Requires). Their access is tested
    once at the start. If it is missing, a warning names the checks that cannot run and why, the run
    carries on, and each of those checks returns a row with Status Investigate and the reason.

    Read-only: the module only sends SELECT queries to the SMS Provider. It needs a Configuration Manager role
    that can read the site (Read-only Analyst is the intent; the lowest role that works is not yet confirmed).

    The rows hold server names, site codes and, for some checks, account names. Keep output out of public places.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost (run it on the site server).
    .PARAMETER SiteCode
    Site code. Found through Get-SctSiteCode when left out.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server. Use it for other credentials: New-CimSession -ComputerName <server> -Credential <account>.
    .EXAMPLE
    Invoke-SctAssessment | Format-Table Id, Priority, Status, Summary -AutoSize
    .EXAMPLE
    Invoke-SctAssessment -SiteServer cm01.contoso.com | Where-Object Status -in Fail, Warning, Investigate
    .EXAMPLE
    $r = Invoke-SctAssessment; $r | Export-SctResult -Path .\run-1.json; $r | Export-SctHtmlReport -Path .\assessment.html
    #>
    [CmdletBinding()]
    param(
        [string] $SiteServer = 'localhost',
        [string] $SiteCode,
        $CimSession
    )
    if (-not $SiteCode) { $SiteCode = Get-SctSiteCode -SiteServer $SiteServer -CimSession $CimSession }
    $common = @{ SiteCode = $SiteCode; SiteServer = $SiteServer; CimSession = $CimSession }
    # Test once what the account can read beyond the SMS Provider, and say up front what will be skipped.
    $access = $null
    $needing = @($script:SctCheckTable | Where-Object { $script:SctRequiresTable.ContainsKey($_.Id) })
    if ($needing.Count -gt 0) {
        $access = Test-SctAccess -SiteServer $SiteServer -CimSession $CimSession
        if (-not $access.ServerWmi) {
            $skipIds = @($needing | Where-Object { $script:SctRequiresTable[$_.Id].Access -eq 'ServerWmi' } | ForEach-Object { $_.Id })
            Write-Warning ("{0} check(s) cannot run because Windows on '{1}' cannot be read with this account ({2}): {3}. The other checks continue. Run on the server itself, or with local administrator rights there, to include them." -f $skipIds.Count, $SiteServer, $access.ServerWmiReason, ($skipIds -join ', '))
        }
    }
    foreach ($check in $script:SctCheckTable) {
        $need = $null
        if ($script:SctRequiresTable.ContainsKey($check.Id)) { $need = $script:SctRequiresTable[$check.Id] }
        if ($access -and $need -and -not $access.($need.Access)) {
            New-SctResult -Id $check.Id -Name $need.Name -Area $need.Area -Status Investigate -SiteCode $SiteCode `
                -Summary ("Could not run: this check needs to read Windows on the site server and the account cannot. {0}" -f $access.ServerWmiReason)
            continue
        }
        # One failing check must not stop the others: its error becomes an Investigate row.
        try {
            & $check.Command @common
        }
        catch {
            # Show the check's real name and area, not the function name. They are written inside the check
            # function as "$name = '...'; $area = '...'", so read them from its text instead of keeping a
            # second copy that could drift.
            $failure = $_
            $shownName = $check.Command; $shownArea = 'Run'
            $definition = [string](Get-Command -Name $check.Command -ErrorAction SilentlyContinue).Definition
            if ($definition -match "\`$name = '((?:[^']|'')+)'") { $shownName = $Matches[1] -replace "''", "'" }
            if ($definition -match "\`$area = '([^']+)'") { $shownArea = $Matches[1] }
            New-SctResult -Id $check.Id -Name $shownName -Area $shownArea -Status Investigate -SiteCode $SiteCode `
                -Summary ("The check could not run: {0}" -f $failure.Exception.Message)
        }
    }
}

function Get-SctRowValue {
    <#
    .SYNOPSIS
    Reads one property of a result row, or returns nothing when the row does not have it.
    .DESCRIPTION
    Rows saved by an older version of the module (before 0.8.0) have no Verified or VerifiedOn property, and
    strict mode makes reading a missing property an error. The output commands read those two properties
    through this function so that old saved runs can still be reported on and compared.
    Internal: not exported.
    .PARAMETER Row
    A result row, new or loaded from a file.
    .PARAMETER Name
    The property to read.
    #>
    [CmdletBinding()]
    param($Row, [Parameter(Mandatory = $true)][string] $Name)
    if ($null -eq $Row) { return }
    $property = $Row.PSObject.Properties[$Name]
    if ($property) { $property.Value }
}

function Get-SctCheck {
    <#
    .SYNOPSIS
    Lists every check with its priority and whether Microsoft documents its data source.
    .DESCRIPTION
    Returns the check table: Id, Command (the function that runs it), Priority (High, Medium, Low),
    DataSource (Documented or Undocumented), Verified (has it been confirmed on a live site), VerifiedOn
    (the Configuration Manager version it was confirmed on), WhatToDo (advice for a finding, for the checks that can end in Fail or Warning; each text reviewed by the maintainer) and Requires (Provider for most checks; ServerWmi
    for checks that also read Windows on the site server and are skipped when that is refused). Use it to see what a run will cover without touching a site.
    Priority: High = Microsoft documents it as blocking a cutover, or it is a known attack path. Medium = needs a
    replacement or cleanup decision. Low = context.
    .EXAMPLE
    Get-SctCheck | Sort-Object Priority | Format-Table
    #>
    [CmdletBinding()]
    param()
    foreach ($check in $script:SctCheckTable) {
        $verifiedOn = $null
        if ($script:SctVerifiedTable.ContainsKey($check.Id)) { $verifiedOn = [string]$script:SctVerifiedTable[$check.Id] }
        [pscustomobject]@{
            Id         = $check.Id
            Command    = $check.Command
            Priority   = $check.Priority
            DataSource = $check.DataSource
            Verified   = [bool]$verifiedOn
            VerifiedOn = $verifiedOn
            Requires   = $(if ($script:SctRequiresTable.ContainsKey($check.Id)) { $script:SctRequiresTable[$check.Id].Access } else { 'Provider' })
            Console    = $(if ($script:SctConsoleTable.ContainsKey($check.Id)) { $script:SctConsoleTable[$check.Id] } else { '(no path recorded)' })
            WhatToDo   = $(if ($script:SctWhatToDoTable.ContainsKey($check.Id)) { $script:SctWhatToDoTable[$check.Id] } else { '' })
        }
    }
}

function Export-SctResult {
    <#
    .SYNOPSIS
    Saves assessment results to a JSON file so a run can be kept, reported on later and compared with another run.
    .DESCRIPTION
    Writes one JSON document: Tool, ModuleVersion, GeneratedAt and Results (one entry per row, with the same
    properties as the result row; CheckedAt as an ISO 8601 date). UTF-8 without a byte order mark. Overwrites
    an existing file. Returns the file.
    .PARAMETER Result
    Result rows from Invoke-SctAssessment or a single check. Accepts the pipeline.
    .PARAMETER Path
    File to write.
    .EXAMPLE
    Invoke-SctAssessment | Export-SctResult -Path .\run-1.json
    .NOTES
    The file holds server names and site codes. Keep it out of public places and out of GitHub.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)] $Result,
        [Parameter(Mandatory = $true)][string] $Path
    )
    # Rows arrive one at a time from the pipeline; collect them and write once at the end.
    begin { $all = New-Object System.Collections.Generic.List[object] }
    process { foreach ($item in @($Result)) { $all.Add($item) } }
    end {
        # Properties are listed by name so the file layout stays stable even if rows gain properties.
        $rows = @(foreach ($item in $all) {
                [ordered]@{
                    Id         = $item.Id
                    Name       = $item.Name
                    Area       = $item.Area
                    Priority   = $item.Priority
                    Status     = $item.Status
                    Summary    = $item.Summary
                    SiteCode   = $item.SiteCode
                    Source     = $item.Source
                    DataSource = $item.DataSource
                    Verified   = [bool](Get-SctRowValue -Row $item -Name 'Verified')
                    VerifiedOn = (Get-SctRowValue -Row $item -Name 'VerifiedOn')
                    Data       = $item.Data
                    CheckedAt  = ([datetime]$item.CheckedAt).ToString('o')
                }
            })
        $document = [ordered]@{
            Tool          = 'SccmToolkit'
            ModuleVersion = $MyInvocation.MyCommand.Module.Version.ToString()
            GeneratedAt   = (Get-Date).ToString('o')
            Results       = $rows
        }
        # .NET file calls do not follow PowerShell's current folder, so resolve the path first.
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
        # Depth 8: the default (2) would flatten Data. UTF-8 without a byte order mark reads the same in 5.1 and 7.
        $json = $document | ConvertTo-Json -Depth 8
        [System.IO.File]::WriteAllText($fullPath, $json, (New-Object System.Text.UTF8Encoding($false)))
        Get-Item -LiteralPath $fullPath
    }
}

function Import-SctResult {
    <#
    .SYNOPSIS
    Reads results saved by Export-SctResult.
    .DESCRIPTION
    Returns the Results entries of the file as objects. They can be piped to Export-SctHtmlReport or given to
    Compare-SctResult. Dates come back as text, and Data as plain objects.
    .PARAMETER Path
    File written by Export-SctResult.
    .EXAMPLE
    Import-SctResult .\run-1.json | Export-SctHtmlReport -Path .\run-1.html
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string] $Path)
    $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    $document = [System.IO.File]::ReadAllText($fullPath) | ConvertFrom-Json
    @($document.Results)
}

function Compare-SctResult {
    <#
    .SYNOPSIS
    Compares two runs and shows which checks changed status, appeared or disappeared.
    .DESCRIPTION
    Matches rows by check Id and returns one row per Id: Change (Added, Removed, Changed, Unchanged),
    StatusBefore, StatusAfter and the newer Summary. Only the status is compared: a count that moved while the
    status stayed the same shows as Unchanged. Use it before and after a migration step, or month to month.
    .PARAMETER Reference
    The earlier run.
    .PARAMETER Difference
    The later run.
    .EXAMPLE
    Compare-SctResult -Reference (Import-SctResult .\run-1.json) -Difference (Import-SctResult .\run-2.json) | Where-Object Change -ne Unchanged
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()] $Reference,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()] $Difference
    )
    $before = @{}; foreach ($item in @($Reference)) { $before[[string]$item.Id] = $item }
    $after = @{}; foreach ($item in @($Difference)) { $after[[string]$item.Id] = $item }
    $ids = @(@($before.Keys) + @($after.Keys) | Sort-Object -Unique)
    foreach ($id in $ids) {
        $old = $before[$id]; $new = $after[$id]
        if (-not $old) { $change = 'Added' }
        elseif (-not $new) { $change = 'Removed' }
        # Only Status is compared. Data is not: counts move all the time and would drown real changes.
        elseif ([string]$old.Status -ne [string]$new.Status) { $change = 'Changed' }
        else { $change = 'Unchanged' }
        $shown = $new; if (-not $shown) { $shown = $old }
        $statusBefore = $null; if ($old) { $statusBefore = [string]$old.Status }
        $statusAfter = $null; if ($new) { $statusAfter = [string]$new.Status }
        [pscustomobject]@{
            Id           = $id
            Name         = $shown.Name
            Change       = $change
            StatusBefore = $statusBefore
            StatusAfter  = $statusAfter
            Summary      = $shown.Summary
        }
    }
}

function Export-SctHtmlReport {
    <#
    .SYNOPSIS
    Writes assessment results as one self-contained HTML page, findings that need attention first.
    .DESCRIPTION
    One file, no scripts, no external files, so it can be mailed or attached. Order: Fail, Warning, Investigate, Skipped, Info,
    Pass; inside each, High priority first. The check name links to its Microsoft Learn page. A check that reads
    undocumented data is marked "(unconfirmed data source)". A Fail or Warning row also says what to do, for the
    checks that have advice (Get-SctCheck, column WhatToDo). All text from
    the site is HTML-encoded.
    Overwrites an existing file. Returns the file.
    .PARAMETER Result
    Result rows. Accepts the pipeline.
    .PARAMETER Path
    File to write.
    .PARAMETER Title
    Heading and page title.
    .EXAMPLE
    Invoke-SctAssessment | Export-SctHtmlReport -Path .\assessment.html -Title "Contoso assessment"
    .NOTES
    The page holds server names and site codes. Keep it out of public places and out of GitHub.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)] $Result,
        [Parameter(Mandatory = $true)][string] $Path,
        [string] $Title = 'Configuration Manager assessment'
    )
    begin { $all = New-Object System.Collections.Generic.List[object] }
    process { foreach ($item in @($Result)) { $all.Add($item) } }
    end {
        # Sort order of the page: what needs attention first, then by priority, then by Id.
        $statusRank = @{ Fail = 0; Warning = 1; Investigate = 2; Skipped = 3; Info = 4; Pass = 5 }
        $priorityRank = @{ High = 0; Medium = 1; Low = 2 }
        $sorted = @($all | Sort-Object -Property `
                @{ Expression = { if ($statusRank.ContainsKey([string]$_.Status)) { $statusRank[[string]$_.Status] } else { 9 } } },
                @{ Expression = { if ($priorityRank.ContainsKey([string]$_.Priority)) { $priorityRank[[string]$_.Priority] } else { 9 } } },
                @{ Expression = { [string]$_.Id } })
        # Everything that came from a site goes through this before it is put in the page, so a name with
        # < or & in it cannot break the page or inject markup.
        $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
        $builder = New-Object System.Text.StringBuilder
        [void]$builder.AppendLine('<!DOCTYPE html>')
        [void]$builder.AppendLine('<html lang="en"><head><meta charset="utf-8">')
        [void]$builder.AppendLine("<title>$(& $encode $Title)</title>")
        [void]$builder.AppendLine('<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b}h1{font-size:1.6rem}table{border-collapse:collapse;width:100%}th,td{border:1px solid #d0d0d0;padding:.4rem .6rem;text-align:left;vertical-align:top;font-size:.9rem}th{background:#f3f3f3}.tiles span{display:inline-block;margin:0 1rem 1rem 0;padding:.4rem .8rem;border:1px solid #d0d0d0;border-radius:4px}.Fail{color:#a4262c;font-weight:600}.Warning{color:#8a5300;font-weight:600}.Investigate{color:#5c2e91;font-weight:600}.Skipped{color:#005a9e;font-weight:600}.Pass{color:#0b6a0b}.Info{color:#404040}.note{color:#555;font-size:.85rem}</style>')
        [void]$builder.AppendLine('</head><body>')
        [void]$builder.AppendLine("<h1>$(& $encode $Title)</h1>")
        [void]$builder.AppendLine('<p class="tiles">')
        foreach ($status in @('Fail', 'Warning', 'Investigate', 'Skipped', 'Info', 'Pass')) {
            $count = @($all | Where-Object { [string]$_.Status -eq $status }).Count
            [void]$builder.AppendLine("<span class=`"$status`">${status}: $count</span>")
        }
        [void]$builder.AppendLine('</p>')
        $skipped = @($all | Where-Object { [string]$_.Status -eq 'Investigate' -and [string]$_.Summary -like 'Could not run:*' }).Count
        if ($skipped -gt 0) {
            [void]$builder.AppendLine("<p class=`"note`"><strong>$skipped check(s) could not run because the account lacked the access they need.</strong> Their rows say why. The site was not judged on those points.</p>")
        }
        # Say plainly how much of the page rests on checks nobody has confirmed on a real site yet.
        $unverified = @($all | Where-Object { -not (Get-SctRowValue -Row $_ -Name 'Verified') }).Count
        if ($unverified -gt 0) {
            [void]$builder.AppendLine("<p class=`"note`"><strong>$unverified of $($all.Count) checks have not yet been verified against a live site.</strong> Treat their findings as pointers to look, and compare them with the console.</p>")
        }
        [void]$builder.AppendLine('<table><thead><tr><th>Status</th><th>Priority</th><th>Check</th><th>Finding</th><th>Area</th><th>Id</th><th>Verified</th></tr></thead><tbody>')
        foreach ($item in $sorted) {
            $status = [string]$item.Status
            $nameCell = & $encode $item.Name
            if ($item.Source) { $nameCell = "<a href=`"$(& $encode $item.Source)`">$nameCell</a>" }
            $finding = & $encode $item.Summary
            if ([string]$item.DataSource -eq 'Undocumented') { $finding = $finding + ' <span class="note">(unconfirmed data source)</span>' }
            # What to do, for a finding (Fail or Warning) whose check has advice. Its closing link becomes clickable.
            if ($status -in @('Fail', 'Warning') -and $script:SctWhatToDoTable.ContainsKey([string]$item.Id)) {
                $advice = & $encode $script:SctWhatToDoTable[[string]$item.Id]
                $advice = [regex]::Replace($advice, 'See (https://\S+)$', 'See <a href="$1">Microsoft''s documentation</a>.')
                $finding = $finding + "<br><span class=`"todo`"><b>What to do:</b> $advice</span>"
            }
            $verifiedCell = 'No'
            $verifiedOn = Get-SctRowValue -Row $item -Name 'VerifiedOn'
            if (Get-SctRowValue -Row $item -Name 'Verified') { $verifiedCell = 'Yes' }
            if ($verifiedOn) { $verifiedCell = "Yes ($(& $encode $verifiedOn))" }
            [void]$builder.AppendLine("<tr><td class=`"$(& $encode $status)`">$(& $encode $status)</td><td>$(& $encode $item.Priority)</td><td>$nameCell</td><td>$finding</td><td>$(& $encode $item.Area)</td><td>$(& $encode $item.Id)</td><td>$verifiedCell</td></tr>")
        }
        [void]$builder.AppendLine('</tbody></table>')
        [void]$builder.AppendLine("<p class=`"note`">$($all.Count) checks. Generated $(& $encode ((Get-Date).ToString('yyyy-MM-dd HH:mm'))) by SccmToolkit $(& $encode $MyInvocation.MyCommand.Module.Version). Read-only assessment; nothing was changed on the site.</p>")
        [void]$builder.AppendLine('</body></html>')
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
        [System.IO.File]::WriteAllText($fullPath, $builder.ToString(), (New-Object System.Text.UTF8Encoding($false)))
        Get-Item -LiteralPath $fullPath
    }
}

# Public commands. Keep this list and FunctionsToExport in SccmToolkit.psd1 the same.
function Get-SctApplicationXml {
    <#
    .SYNOPSIS
    Returns the definition (XML) of one application. Unit tests replace this function.
    .DESCRIPTION
    The definition of an application is a lazy property (SDMPackageXML): a query does not fill it, the single
    object has to be fetched again. That second read cannot go through Get-SctCimData, so it is kept in this
    one small function, which tests mock.

    Internal: not exported. Read-only.
    .PARAMETER Application
    One row of SMS_Application as returned by Get-SctCimData.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)] $Application)
    $full = $Application | Get-CimInstance -ErrorAction Stop
    [string]$full.SDMPackageXML
}

function ConvertFrom-SctApplicationXml {
    <#
    .SYNOPSIS
    Reads the deployment types out of an application definition.
    .DESCRIPTION
    Takes the XML that Configuration Manager stores for an application and returns one object per deployment
    type: its name, technology (MSI, Script, and so on), install and uninstall command lines, content source
    folder, how it is detected, and whether it installs for the system or the user.

    The XML is read by element name without regard to namespace, and every field is optional: a field that is
    not found comes back empty instead of failing, because the layout differs between technologies.

    Internal: not exported. Changes nothing.
    .PARAMETER Xml
    The application definition (SDMPackageXML).
    .NOTES
    NOT VERIFIED against a real application: the lab site has none. The element and argument names
    (DeploymentType, Technology, Installer, Location, InstallCommandLine, UninstallCommandLine, ExecutionContext,
    DetectAction/Provider, ProductCode) are from general knowledge of the format.
    #>
    [CmdletBinding()]
    param([string] $Xml)
    if (-not $Xml) { return }
    try { $document = [xml]$Xml } catch { return }
    $first = { param($node, $xpath) $found = $node.SelectSingleNode($xpath); if ($found) { ([string]$found.InnerText).Trim() } else { '' } }
    foreach ($type in @($document.SelectNodes("//*[local-name()='DeploymentType']"))) {
        $provider = & $first $type ".//*[local-name()='DetectAction']/*[local-name()='Provider']"
        $productCode = & $first $type ".//*[local-name()='DetectAction']//*[local-name()='Arg'][@Name='ProductCode']"
        $detection = $provider
        if ($provider -eq 'MSI' -and $productCode) { $detection = "MSI product code $productCode" }
        elseif ($provider -eq 'Local') { $detection = 'Rules (file, registry or installer)' }
        elseif ($provider -eq 'Script') { $detection = 'Script' }
        [pscustomobject]@{
            DeploymentType   = & $first $type "./*[local-name()='Title']"
            Technology       = & $first $type "./*[local-name()='Technology']"
            InstallCommand   = & $first $type ".//*[local-name()='InstallAction']//*[local-name()='Arg'][@Name='InstallCommandLine']"
            UninstallCommand = & $first $type ".//*[local-name()='UninstallAction']//*[local-name()='Arg'][@Name='UninstallCommandLine']"
            ContentSource    = & $first $type ".//*[local-name()='Contents']/*[local-name()='Content']/*[local-name()='Location']"
            Detection        = $detection
            RunsAs           = & $first $type ".//*[local-name()='InstallAction']//*[local-name()='Arg'][@Name='ExecutionContext']"
        }
    }
}

function Export-SctApplicationInventory {
    <#
    .SYNOPSIS
    Exports every application and deployment type, with what is needed to repackage it for Intune.
    .DESCRIPTION
    DRAFT (0.14.0): added for the maintainer to try; its shape may change. It has not been run against a
    site that has applications.

    Read-only. For each current application at the site it writes one row per deployment type: application
    name, version, publisher, whether it is deployed, retired or superseded, and for the deployment type its
    technology, install and uninstall command lines, content source folder, detection method and install
    context. An application whose definition cannot be read still gets a row, with the reason.

    Writes two files into -Path: applications.csv (for Excel) and applications.json. Returns the rows with
    -PassThru. This is the worklist for repackaging applications as Intune Win32 apps; it does not package or
    upload anything.

    One extra read per application is needed to get its definition, so it takes longer than a check: allow
    roughly a second per ten applications.
    .PARAMETER SiteCode
    Three-character site code. Found automatically when left out.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost. A remote name needs WinRM (CIM) access to it.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server.
    .PARAMETER Path
    Folder to write into. Created when missing. Default: .\Output in the folder you run from.
    .PARAMETER PassThru
    Also return the rows.
    .EXAMPLE
    Export-SctApplicationInventory -Path .\Output
    .EXAMPLE
    Export-SctApplicationInventory -PassThru | Where-Object Deployed | Sort-Object Application | Format-Table Application, Technology, InstallCommand
    .OUTPUTS
    The two files; with -PassThru, the rows.
    .NOTES
    NOT VERIFIED: see ConvertFrom-SctApplicationXml. The files hold application names, command lines and
    server paths of a site, and command lines sometimes carry licence keys or passwords. Keep them out of
    public places and out of GitHub.
    .LINK
    https://learn.microsoft.com/intune/app-management/deployment/win32
    #>
    [CmdletBinding()]
    param(
        [string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [string] $Path = (Join-Path (Get-Location) 'Output'),
        [switch] $PassThru
    )
    if (-not $SiteCode) { $SiteCode = Get-SctSiteCode -SiteServer $SiteServer -CimSession $CimSession }
    $applications = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession `
            -Query 'SELECT * FROM SMS_Application WHERE IsLatest = 1')
    $rows = New-Object System.Collections.Generic.List[object]
    $done = 0
    foreach ($application in ($applications | Sort-Object LocalizedDisplayName)) {
        $done++
        Write-Progress -Activity 'Reading application definitions' -Status "$done of $($applications.Count): $($application.LocalizedDisplayName)" -PercentComplete (100 * $done / [Math]::Max(1, $applications.Count))
        $common = [ordered]@{
            Application = [string]$application.LocalizedDisplayName
            Version     = [string]$application.SoftwareVersion
            Publisher   = [string]$application.Manufacturer
            Deployed    = [bool]$application.IsDeployed
            Retired     = [bool]$application.IsExpired
            Superseded  = [bool]$application.IsSuperseded
        }
        $types = @(); $note = ''
        try { $types = @(ConvertFrom-SctApplicationXml -Xml (Get-SctApplicationXml -Application $application)) }
        catch { $note = "Definition not read: $($_.Exception.Message)" }
        if ($types.Count -eq 0) {
            if (-not $note) { $note = 'No deployment type found in the definition.' }
            $types = @([pscustomobject]@{ DeploymentType = ''; Technology = ''; InstallCommand = ''; UninstallCommand = ''; ContentSource = ''; Detection = ''; RunsAs = '' })
        }
        foreach ($type in $types) {
            $row = [ordered]@{}
            foreach ($key in $common.Keys) { $row[$key] = $common[$key] }
            foreach ($property in $type.PSObject.Properties) { $row[$property.Name] = $property.Value }
            $row['Note'] = $note
            $rows.Add([pscustomobject]$row)
        }
    }
    Write-Progress -Activity 'Reading application definitions' -Completed
    $folder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    if (-not (Test-Path -LiteralPath $folder)) { [void](New-Item -ItemType Directory -Path $folder -Force) }
    $csv = Join-Path $folder 'applications.csv'; $json = Join-Path $folder 'applications.json'
    if ($rows.Count -gt 0) { $rows | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8 }
    else { [System.IO.File]::WriteAllText($csv, "Application,Version,Publisher,Deployed,Retired,Superseded,DeploymentType,Technology,InstallCommand,UninstallCommand,ContentSource,Detection,RunsAs,Note`r`n", (New-Object System.Text.UTF8Encoding($false))) }
    $document = [pscustomobject]@{ Tool = 'SccmToolkit'; SiteCode = $SiteCode; GeneratedAt = (Get-Date).ToString('o'); Applications = $rows.ToArray() }
    [System.IO.File]::WriteAllText($json, ($document | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "$($applications.Count) application(s), $($rows.Count) row(s) written to $folder (applications.csv, applications.json). Keep these files out of public places."
    # ToArray: wrapping a generic list in @( ) can fail with "Argument types do not match".
    if ($PassThru) { $rows.ToArray() }
    else { Get-Item -LiteralPath $csv, $json }
}

function Export-SctVerificationSheet {
    <#
    .SYNOPSIS
    Writes a worksheet for comparing a run with the console: each finding, where to look, and a box to tick.
    .DESCRIPTION
    DRAFT (0.14.0): added for the maintainer to try; its shape may change.

    Takes the rows of a run and writes one Markdown file. For every check it shows the finding the toolkit
    reported, the place in the Configuration Manager console where the same thing can be seen, whether the
    check is already verified, and an empty "Matches?" column to fill in. Checks that are not yet verified
    come first, because those are the ones worth a look.

    Use it on the first run at any site, and whenever a check is new. A check whose finding matched the console
    can then be added to $script:SctVerifiedTable by a maintainer (see docs/04-maintaining.md).

    Nothing is contacted: it works from rows in memory or from a saved run. Overwrites an existing file.
    Returns the file.
    .PARAMETER Result
    Result rows. Accepts the pipeline (Invoke-SctAssessment, or Import-SctResult for a saved run).
    .PARAMETER Path
    File to write, for example .\verify.md.
    .EXAMPLE
    Import-SctResult .\Output\20261207-124214\results.json | Export-SctVerificationSheet -Path .\verify.md
    .OUTPUTS
    The file that was written.
    .NOTES
    The console paths come from $script:SctConsoleTable and are from general knowledge of the product; they
    can differ slightly by version. The file holds the findings of a site: keep it out of public places.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)] $Result,
        [Parameter(Mandatory = $true)][string] $Path
    )
    begin { $all = New-Object System.Collections.Generic.List[object] }
    process { foreach ($item in @($Result)) { $all.Add($item) } }
    end {
        # A pipe or a line break inside a cell would break the Markdown table.
        $cell = { param($text) (([string]$text) -replace '\|', '/' -replace "`r?`n", ' ').Trim() }
        $sorted = @($all | Sort-Object -Property @{ Expression = { [bool](Get-SctRowValue -Row $_ -Name 'Verified') } }, @{ Expression = { [string]$_.Area } }, @{ Expression = { [string]$_.Id } })
        $notVerified = @($all | Where-Object { -not (Get-SctRowValue -Row $_ -Name 'Verified') }).Count
        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add('# Console comparison worksheet')
        $lines.Add('')
        $lines.Add("$($all.Count) checks, $notVerified not yet verified against a live site (listed first). For each row, open the place named under ""Where to look"" and write Yes or No under ""Matches?"". A No is a fault in the toolkit worth reporting.")
        $lines.Add('')
        $lines.Add('| Id | Check | The toolkit found | Where to look | Verified | Matches? |')
        $lines.Add('|---|---|---|---|---|---|')
        foreach ($row in $sorted) {
            $where = '(no path recorded)'
            if ($script:SctConsoleTable.ContainsKey([string]$row.Id)) { $where = $script:SctConsoleTable[[string]$row.Id] }
            $verified = 'No'
            $verifiedOn = Get-SctRowValue -Row $row -Name 'VerifiedOn'
            if ($verifiedOn) { $verified = "Yes ($verifiedOn)" }
            $lines.Add("| $(& $cell $row.Id) | $(& $cell $row.Name) | $(& $cell $row.Status): $(& $cell $row.Summary) | $(& $cell $where) | $verified |  |")
        }
        $lines.Add('')
        $lines.Add("Written $((Get-Date).ToString('yyyy-MM-dd HH:mm')) by SccmToolkit $($MyInvocation.MyCommand.Module.Version). This file holds findings of a site: keep it out of public places.")
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
        [System.IO.File]::WriteAllLines($fullPath, $lines, (New-Object System.Text.UTF8Encoding($false)))
        Get-Item -LiteralPath $fullPath
    }
}

function ConvertTo-SctDocumentHtml {
    <#
    .SYNOPSIS
    Turns the Data of a result row into HTML: a name-and-value table for an object, a table for a list of objects.
    .DESCRIPTION
    Internal: not exported. Used by Export-SctSiteDocumentation. Goes at most four levels deep; anything deeper is
    written as compact JSON text so a page can never grow without end. All text is HTML-encoded.
    .PARAMETER Value
    The value to render.
    .PARAMETER Depth
    How deep this call is. Callers leave it at 0.
    #>
    [CmdletBinding()]
    param($Value, [int] $Depth = 0)
    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
    if ($null -eq $Value) { return '' }
    if ($Value -is [string] -or $Value -is [ValueType]) { return (& $encode $Value) }
    if ($Depth -ge 4) { return (& $encode ($Value | ConvertTo-Json -Depth 3 -Compress)) }
    if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [System.Collections.IDictionary]) {
        $items = @($Value)
        if ($items.Count -eq 0) { return '<span class="note">none</span>' }
        $simple = @($items | Where-Object { $null -eq $_ -or $_ -is [string] -or $_ -is [ValueType] })
        if ($simple.Count -eq $items.Count) { return (& $encode ($items -join ', ')) }
        # A list of objects becomes one table; the columns are the names found on any item, in first-seen order.
        $columns = New-Object System.Collections.Generic.List[string]
        foreach ($item in $items) { foreach ($p in @($item.PSObject.Properties)) { if (-not $columns.Contains($p.Name)) { $columns.Add($p.Name) } } }
        $b = New-Object System.Text.StringBuilder
        [void]$b.Append('<table><tr>')
        foreach ($c in $columns) { [void]$b.Append("<th>$(& $encode $c)</th>") }
        [void]$b.Append('</tr>')
        foreach ($item in $items) {
            [void]$b.Append('<tr>')
            foreach ($c in $columns) {
                $cell = $null
                $prop = $item.PSObject.Properties[$c]
                if ($null -ne $prop) { $cell = $prop.Value }
                [void]$b.Append("<td>$(ConvertTo-SctDocumentHtml -Value $cell -Depth ($Depth + 1))</td>")
            }
            [void]$b.Append('</tr>')
        }
        [void]$b.Append('</table>')
        return $b.ToString()
    }
    $pairs = @()
    if ($Value -is [System.Collections.IDictionary]) { $pairs = @($Value.Keys | ForEach-Object { [pscustomobject]@{ Name = $_; Value = $Value[$_] } }) }
    else { $pairs = @($Value.PSObject.Properties | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Value = $_.Value } }) }
    if ($pairs.Count -eq 0) { return '' }
    $b = New-Object System.Text.StringBuilder
    [void]$b.Append('<table class="kv">')
    foreach ($pair in $pairs) { [void]$b.Append("<tr><th>$(& $encode $pair.Name)</th><td>$(ConvertTo-SctDocumentHtml -Value $pair.Value -Depth ($Depth + 1))</td></tr>") }
    [void]$b.Append('</table>')
    $b.ToString()
}

# ---- Full site documentation ("list everything"), roadmap item 15 -----------------------------------------
# One entry per listing. The engine (Get-SctSiteInventory) sends the query, keeps EVERY property that comes back
# for the data file, and shows the Fields on the page. Field = property name, then the column heading.
# Maintainer's choices (2026-12-10): four groups, a page per group with an index; migration fields on the page and
# everything in the data file; written on every assessment run unless -NoDocumentation.
# NONE of these listings has been read on a live site by this toolkit: class and property names are from
# Microsoft's SMS Provider reference and from what the checks already read. A class that is missing gives a listing
# marked "could not be read"; a property that is missing gives an empty column, named in the listing's note.
# To add a listing: add an entry here, add made-up rows for it to tests/SccmSiteInventory.Tests.ps1, nothing else.
$script:SctInventoryGroup = [ordered]@{
    Rebuild = 'What must be rebuilt in Intune'
    Assign  = 'Who gets what'
    Updates = 'Windows updates'
    Site    = 'The site itself'
}
$script:SctInventoryTable = @(
    # --- What must be rebuilt in Intune
    @{ Key = 'applications'; Group = 'Rebuild'; Title = 'Applications and deployment types'; Special = 'Applications'
        Why = 'Each deployment type becomes an Intune Win32 or line-of-business app: its install command, detection and content are the work list.'
        Fields = @('Application', 'Application', 'Version', 'Version', 'Publisher', 'Publisher', 'Deployed', 'Deployed', 'Retired', 'Retired', 'Superseded', 'Superseded', 'DeploymentType', 'Deployment type', 'Technology', 'Technology', 'InstallCommand', 'Install command', 'UninstallCommand', 'Uninstall command', 'ContentSource', 'Content source', 'Detection', 'Detection', 'RunsAs', 'Runs as', 'Note', 'Note') }
    @{ Key = 'packages'; Group = 'Rebuild'; Title = 'Packages'; Query = 'SELECT * FROM SMS_Package WHERE PackageType = 0'; Sort = 'Name'
        Why = 'Classic packages have no detection method; each needs one written when it becomes an Intune app, or is dropped.'
        Fields = @('Name', 'Package', 'Version', 'Version', 'Manufacturer', 'Publisher', 'PackageID', 'Package ID', 'PkgSourcePath', 'Source folder', 'IsPredefinedPackage', 'Built in', 'LastRefreshTime', 'Last updated') }
    @{ Key = 'programs'; Group = 'Rebuild'; Title = 'Programs of packages'; Query = 'SELECT * FROM SMS_Program'; Sort = 'PackageID'
        Why = 'The command line a package runs. Match on Package ID with the package list.'
        Fields = @('PackageID', 'Package ID', 'ProgramName', 'Program', 'CommandLine', 'Command line', 'Comment', 'Comment') }
    @{ Key = 'task-sequences'; Group = 'Rebuild'; Title = 'Task sequences'; Query = 'SELECT * FROM SMS_TaskSequencePackage'; Sort = 'Name'
        Why = 'Operating system deployment is replaced by Windows Autopilot; other task sequences become apps or scripts. The steps of each are not listed yet.'
        Fields = @('Name', 'Task sequence', 'PackageID', 'Package ID', 'Description', 'Description', 'BootImageID', 'Boot image', 'LastRefreshTime', 'Last updated') }
    @{ Key = 'scripts'; Group = 'Rebuild'; Title = 'Scripts (Run Scripts)'; Query = 'SELECT * FROM SMS_Scripts'; Sort = 'ScriptName'
        Why = 'Each becomes an Intune platform script or a Remediation run on demand.'
        Fields = @('ScriptName', 'Script', 'Author', 'Author', 'ApprovalState', 'Approval state', 'LastUpdateTime', 'Last updated') }
    @{ Key = 'baselines'; Group = 'Rebuild'; Title = 'Configuration baselines'; Query = 'SELECT * FROM SMS_ConfigurationBaselineInfo'; Sort = 'LocalizedDisplayName'
        Why = 'Each deployed baseline becomes a compliance policy, a settings catalog profile or a Remediation.'
        Fields = @('LocalizedDisplayName', 'Baseline', 'IsEnabled', 'Enabled', 'IsAssigned', 'Deployed', 'AssignedCount', 'Deployments', 'DateLastModified', 'Last changed', 'LastModifiedBy', 'Changed by') }
    @{ Key = 'configuration-policies'; Group = 'Rebuild'; Title = 'Configuration policies'; Query = 'SELECT * FROM SMS_ConfigurationPolicy'; Sort = 'LocalizedDisplayName'
        Why = 'Settings policies made in the console (for example co-management, Windows Hello, BitLocker, firewall). Each needs its Intune counterpart.'
        Fields = @('LocalizedDisplayName', 'Policy', 'LocalizedDescription', 'Description', 'IsAssigned', 'Deployed', 'DateLastModified', 'Last changed') }
    @{ Key = 'antimalware'; Group = 'Rebuild'; Title = 'Antimalware policies'; Query = 'SELECT * FROM SMS_AntimalwareSettings'; Sort = 'Priority'
        Why = 'Each becomes a Microsoft Defender Antivirus policy in Intune endpoint security.'
        Fields = @('Name', 'Policy', 'Description', 'Description', 'Priority', 'Priority', 'AssignmentCount', 'Deployments') }
    @{ Key = 'boot-images'; Group = 'Rebuild'; Title = 'Boot images'; Query = 'SELECT * FROM SMS_BootImagePackage'; Sort = 'Name'
        Why = 'Needed only while task sequences still run; retired with imaging.'
        Fields = @('Name', 'Boot image', 'PackageID', 'Package ID', 'Version', 'Version', 'Architecture', 'Architecture', 'PkgSourcePath', 'Source') }
    @{ Key = 'os-images'; Group = 'Rebuild'; Title = 'Operating system images'; Query = 'SELECT * FROM SMS_ImagePackage'; Sort = 'Name'
        Why = 'Replaced by Windows Autopilot with the image the device ships with.'
        Fields = @('Name', 'Image', 'PackageID', 'Package ID', 'Version', 'Version', 'PkgSourcePath', 'Source') }
    @{ Key = 'driver-packages'; Group = 'Rebuild'; Title = 'Driver packages'; Query = 'SELECT * FROM SMS_DriverPackage'; Sort = 'Name'
        Why = 'Drivers move to Windows Update driver policies in Intune.'
        Fields = @('Name', 'Driver package', 'PackageID', 'Package ID', 'Version', 'Version', 'PkgSourcePath', 'Source') }
    # --- Who gets what
    @{ Key = 'collections'; Group = 'Assign'; Title = 'Collections'; Query = 'SELECT * FROM SMS_Collection'; Sort = 'Name'
        Why = 'Collections that have deployments become Microsoft Entra groups or Intune filters. The membership rules of each are not listed yet.'
        Fields = @('Name', 'Collection', 'CollectionID', 'Collection ID', 'CollectionType', 'Type (1 user, 2 device)', 'MemberCount', 'Members', 'LimitToCollectionName', 'Limited to', 'RefreshType', 'Refresh type', 'IsBuiltIn', 'Built in', 'ServiceWindowsCount', 'Maintenance windows', 'CollectionVariablesCount', 'Variables', 'Comment', 'Comment') }
    @{ Key = 'deployments'; Group = 'Assign'; Title = 'Deployments'; Query = 'SELECT * FROM SMS_DeploymentSummary'; Sort = 'CollectionName'
        Why = 'What is deployed to which collection: the assignments to recreate in Intune.'
        Fields = @('SoftwareName', 'What', 'CollectionName', 'Collection', 'CollectionID', 'Collection ID', 'FeatureType', 'Kind (number)', 'DeploymentIntent', 'Intent (1 required, 2 available)', 'NumberTargeted', 'Targeted', 'NumberSuccess', 'Success', 'NumberErrors', 'Errors', 'DeploymentTime', 'Deployed on') }
    @{ Key = 'client-settings'; Group = 'Assign'; Title = 'Client settings'; Query = 'SELECT * FROM SMS_ClientSettings'; Sort = 'Priority'
        Why = 'Custom client settings show what the organisation changed from the defaults. The value of each setting is not listed yet.'
        Fields = @('Name', 'Client settings', 'Description', 'Description', 'Type', 'Type (0 default, 1 device, 2 user)', 'Priority', 'Priority', 'Enabled', 'Enabled', 'AssignmentCount', 'Deployments') }
    # --- Windows updates
    @{ Key = 'update-sync'; Group = 'Updates'; Title = 'Software update point synchronization'; Query = 'SELECT * FROM SMS_SUPSyncStatus'; Sort = 'WSUSServerName'
        Why = 'Whether the site still synchronizes updates, and when it last did.'
        Fields = @('WSUSServerName', 'Server', 'SiteCode', 'Site', 'LastSyncState', 'Last state', 'LastSyncErrorCode', 'Last error', 'LastSuccessfulSyncTime', 'Last success') }
    @{ Key = 'update-categories'; Group = 'Updates'; Title = 'Products and classifications synchronized'; Query = 'SELECT * FROM SMS_UpdateCategoryInstance WHERE IsSubscribed = 1'; Sort = 'LocalizedCategoryInstanceName'
        Why = 'What the site patches today: the scope to cover with update rings, feature and driver policies or Windows Autopatch.'
        Fields = @('LocalizedCategoryInstanceName', 'Name', 'CategoryTypeName', 'Kind') }
    @{ Key = 'update-groups'; Group = 'Updates'; Title = 'Software update groups'; Query = 'SELECT * FROM SMS_AuthorizationList'; Sort = 'LocalizedDisplayName'
        Why = 'How updates are grouped and released today.'
        Fields = @('LocalizedDisplayName', 'Update group', 'LocalizedDescription', 'Description', 'IsDeployed', 'Deployed', 'NumberOfCollectionsDeployed', 'Collections', 'DateCreated', 'Created', 'DateLastModified', 'Last changed') }
    @{ Key = 'update-packages'; Group = 'Updates'; Title = 'Software update deployment packages'; Query = 'SELECT * FROM SMS_SoftwareUpdatesPackage'; Sort = 'Name'
        Why = 'Content the site holds for updates; removed with the software update point.'
        Fields = @('Name', 'Deployment package', 'PackageID', 'Package ID', 'PkgSourcePath', 'Source folder', 'LastRefreshTime', 'Last updated') }
    @{ Key = 'auto-deployment-rules'; Group = 'Updates'; Title = 'Automatic deployment rules and servicing plans'; Query = 'SELECT * FROM SMS_AutoDeployment'; Sort = 'Name'
        Why = 'The automation to replace with update rings and deadlines.'
        Fields = @('Name', 'Rule', 'Description', 'Description', 'AutoDeploymentEnabled', 'Enabled', 'IsServicingPlan', 'Servicing plan', 'CollectionID', 'Collection ID', 'LastRunTime', 'Last run', 'LastErrorCode', 'Last error') }
    @{ Key = 'third-party-catalogs'; Group = 'Updates'; Title = 'Third-party update catalogs'; Query = 'SELECT * FROM SMS_ISVCatalogs'; Sort = 'PublisherName'
        Why = 'Third-party patching has no direct Intune equivalent; each catalog needs a decision.'
        Fields = @('PublisherName', 'Publisher', 'CatalogName', 'Catalog', 'SubscriptionState', 'Subscribed', 'LastSyncTime', 'Last sync') }
    # --- The site itself
    @{ Key = 'sites'; Group = 'Site'; Title = 'Sites'; Query = 'SELECT * FROM SMS_Site'; Sort = 'SiteCode'
        Why = 'The hierarchy to retire, in order: secondary sites, then primaries, then a central administration site.'
        Fields = @('SiteCode', 'Site', 'SiteName', 'Name', 'Type', 'Type (1 secondary, 2 primary, 4 central)', 'ReportingSiteCode', 'Reports to', 'Version', 'Version', 'BuildNumber', 'Build', 'ServerName', 'Server', 'InstallDir', 'Installed in') }
    @{ Key = 'site-system-roles'; Group = 'Site'; Title = 'Site system roles'; Query = 'SELECT * FROM SMS_SystemResourceList'; Sort = 'ServerName'
        Why = 'Every role on every server: the list to remove one by one at decommission.'
        Fields = @('ServerName', 'Server', 'RoleName', 'Role', 'SiteCode', 'Site') }
    @{ Key = 'distribution-points'; Group = 'Site'; Title = 'Distribution points'; Query = 'SELECT * FROM SMS_DistributionPointInfo'; Sort = 'ServerName'
        Why = 'Content servers and what each still does (PXE, pull, cloud).'
        Fields = @('ServerName', 'Server', 'SiteCode', 'Site', 'IsPXE', 'PXE', 'PXEPassword', 'PXE password set', 'IsPullDP', 'Pull', 'IsPeerDP', 'Client peer', 'IsMulticast', 'Multicast', 'Description', 'Description') }
    @{ Key = 'boundaries'; Group = 'Site'; Title = 'Boundaries'; Query = 'SELECT * FROM SMS_Boundary'; Sort = 'DisplayName'
        Why = 'The network locations the site knows; a record of sites and subnets for the "before" picture.'
        Fields = @('DisplayName', 'Boundary', 'BoundaryType', 'Type (0 subnet, 1 AD site, 2 IPv6, 3 range, 4 VPN)', 'Value', 'Value', 'GroupCount', 'In groups') }
    @{ Key = 'boundary-groups'; Group = 'Site'; Title = 'Boundary groups'; Query = 'SELECT * FROM SMS_BoundaryGroup'; Sort = 'Name'
        Why = 'Which networks use which servers.'
        Fields = @('Name', 'Boundary group', 'Description', 'Description', 'MemberCount', 'Boundaries', 'SiteSystemCount', 'Site systems', 'DefaultSiteCode', 'Assigns site') }
    @{ Key = 'administrators'; Group = 'Site'; Title = 'Administrative users'; Query = 'SELECT * FROM SMS_Admin'; Sort = 'LogonName'
        Why = 'Who can administer the site; the access to remove at the end.'
        Fields = @('LogonName', 'Account', 'IsGroup', 'Group', 'RoleNames', 'Roles', 'CollectionNames', 'Collections', 'CategoryNames', 'Scopes') }
    @{ Key = 'security-roles'; Group = 'Site'; Title = 'Security roles'; Query = 'SELECT * FROM SMS_Role'; Sort = 'RoleName'
        Why = 'Custom roles show how administration was divided; Intune roles and scope tags take their place.'
        Fields = @('RoleName', 'Role', 'RoleDescription', 'Description', 'IsBuiltIn', 'Built in', 'NumberOfAdmins', 'Administrators') }
    @{ Key = 'maintenance-tasks'; Group = 'Site'; Title = 'Site maintenance tasks'; Query = 'SELECT * FROM SMS_SCI_SQLTask'; Sort = 'ItemName'
        Why = 'Which housekeeping runs, including the site backup.'
        Fields = @('ItemName', 'Task', 'SiteCode', 'Site', 'Enabled', 'Enabled', 'DeleteOlderThan', 'Delete older than (days)', 'DeviceName', 'Backup location', 'DaysOfWeek', 'Days (bit mask)') }
    @{ Key = 'site-updates'; Group = 'Site'; Title = 'Updates and servicing history'; Query = 'SELECT * FROM SMS_CM_UpdatePackages'; Sort = 'DateReleased'
        Why = 'Which Configuration Manager versions and hotfixes were installed, and what is still offered.'
        Fields = @('Name', 'Update', 'FullVersion', 'Version', 'State', 'State (number)', 'DateReleased', 'Released', 'LastUpdateTime', 'Last change') }
    @{ Key = 'forests'; Group = 'Site'; Title = 'Active Directory forests'; Query = 'SELECT * FROM SMS_ADForest'; Sort = 'ForestFQDN'
        Why = 'Where the site discovers and publishes; the directory entries to clean up at the end.'
        Fields = @('ForestFQDN', 'Forest', 'Description', 'Description', 'EnableDiscovery', 'Discovery', 'PublishingStatus', 'Publishing status') }
)

function ConvertTo-SctInventoryValue {
    <#
    .SYNOPSIS
    Turns one property value from the SMS Provider into text or a number for a file. Internal.
    .DESCRIPTION
    Dates become ISO text; lists are joined with "; "; an embedded object becomes its text; binary data is not
    kept (only its length). Nothing is interpreted: numbers stay numbers, so the data file is what the site said.
    #>
    [CmdletBinding()]
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [datetime]) { return $Value.ToString('yyyy-MM-ddTHH:mm:ss') }
    if ($Value -is [byte[]]) { return "(binary, $($Value.Length) bytes)" }
    if ($Value -is [string] -or $Value -is [bool] -or $Value -is [ValueType]) { return $Value }
    if ($Value -is [System.Collections.IEnumerable]) { return (@($Value | ForEach-Object { [string](ConvertTo-SctInventoryValue -Value $_) }) -join '; ') }
    [string]$Value
}

function Get-SctSiteInventory {
    <#
    .SYNOPSIS
    Reads the full listings of a site (applications, collections, update settings, roles and more) for the site
    documentation.
    .DESCRIPTION
    WHAT IT IS FOR: the assessment says what needs attention; this says what is there, object by object, as the
    starting point of a migration plan and as the record of the site before it changes. The listings are in four
    groups chosen by the maintainer: what must be rebuilt in Intune, who gets what, Windows updates, the site itself.

    READ-ONLY. Every listing is one SELECT through Get-SctCimData, the same single reader the checks use. The
    applications listing also reads each application's definition (one extra read per application; allow about a
    second per ten applications).

    WHAT COMES BACK: one object with the site code, the time, and Listings. Each listing has Key, Group, Title, Why
    (why it matters for a migration), Status (Read, Empty or NotRead), Note, Columns (heading and property of the
    fields shown on the page), Rows (those fields) and Data (every property the site returned, for the data file).

    WHEN A READ FAILS the listing has Status NotRead and the reason in Note; the others still run. A field whose
    property the site does not have stays empty and is named in Note, so a wrong property name is visible, not hidden.

    NOT VERIFIED: no listing has been read on a live site by this toolkit yet (docs/07, item 15).
    NOT LISTED YET: the steps of task sequences, the membership rules of collections, the value of each client
    setting, maintenance window schedules, discovery method settings.
    .PARAMETER SiteCode
    Three-character site code. Found automatically when left out.
    .PARAMETER SiteServer
    Server that hosts the SMS Provider. Default: localhost.
    .PARAMETER CimSession
    An existing CIM session to the SMS Provider server.
    .PARAMETER Group
    Read only these groups: Rebuild, Assign, Updates, Site. Default: all four.
    .PARAMETER SkipApplicationDetail
    Do not read each application's definition; the applications listing is then left out. For a very large site.
    .EXAMPLE
    Get-SctSiteInventory | Export-SctSiteInventory -Path .\Output\documentation
    .EXAMPLE
    (Get-SctSiteInventory -Group Updates).Listings | Format-Table Title, Status, @{ n = 'Rows'; e = { $_.Rows.Count } }
    .OUTPUTS
    One inventory object.
    .NOTES
    The result names servers, accounts, applications and collections of a site, and command lines that can carry
    keys or passwords. Keep it out of public places and out of GitHub.
    .LINK
    https://learn.microsoft.com/intune/configmgr/develop/reference/misc/sms-provider-wmi-schema-reference
    #>
    [CmdletBinding()]
    param(
        [string] $SiteCode,
        [string] $SiteServer = 'localhost',
        $CimSession,
        [ValidateSet('Rebuild', 'Assign', 'Updates', 'Site')][string[]] $Group = @('Rebuild', 'Assign', 'Updates', 'Site'),
        [switch] $SkipApplicationDetail
    )
    if (-not $SiteCode) { $SiteCode = Get-SctSiteCode -SiteServer $SiteServer -CimSession $CimSession }
    $listings = New-Object System.Collections.Generic.List[object]
    $wanted = @($script:SctInventoryTable | Where-Object { $Group -contains $_.Group })
    $done = 0
    foreach ($entry in $wanted) {
        $done++
        Write-Progress -Activity 'Reading the site for its documentation' -Status "$done of $($wanted.Count): $($entry.Title)" -PercentComplete (100 * $done / [Math]::Max(1, $wanted.Count))
        $columns = @(for ($i = 0; $i -lt $entry.Fields.Count; $i += 2) { [pscustomobject]@{ Property = $entry.Fields[$i]; Heading = $entry.Fields[$i + 1] } })
        $status = 'Read'; $note = ''; $objects = @()
        try {
            if ($entry.ContainsKey('Special') -and $entry.Special -eq 'Applications') {
                if ($SkipApplicationDetail) { continue }
                $temp = Join-Path ([System.IO.Path]::GetTempPath()) ('sct-apps-' + [guid]::NewGuid().ToString('N'))
                try { $objects = @(Export-SctApplicationInventory -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Path $temp -PassThru) }
                finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue } }
            }
            else {
                $objects = @(Get-SctCimData -SiteCode $SiteCode -SiteServer $SiteServer -CimSession $CimSession -Query $entry.Query)
                if ($entry.ContainsKey('Sort')) { $objects = @($objects | Sort-Object -Property $entry.Sort) }
            }
        }
        catch { $status = 'NotRead'; $note = "Could not be read: $($_.Exception.Message)" }
        $rows = New-Object System.Collections.Generic.List[object]
        $data = New-Object System.Collections.Generic.List[object]
        $missing = @{}
        foreach ($object in $objects) {
            if ($null -eq $object) { continue }
            # Every property the site returned. A CIM instance lists its own; a plain object (tests, the
            # application rows) lists its note properties.
            $all = [ordered]@{}
            $names = @()
            if ($null -ne $object.PSObject.Properties['CimInstanceProperties']) { $names = @($object.CimInstanceProperties | ForEach-Object { $_.Name }) }
            else { $names = @($object.PSObject.Properties | Where-Object { $_.MemberType -in @('NoteProperty', 'Property') } | ForEach-Object { $_.Name }) }
            foreach ($name in $names) { $all[$name] = ConvertTo-SctInventoryValue -Value $object.$name }
            $data.Add([pscustomobject]$all)
            $row = [ordered]@{}
            foreach ($column in $columns) {
                if ($all.Contains($column.Property)) { $row[$column.Property] = $all[$column.Property] }
                else { $row[$column.Property] = $null; $missing[$column.Property] = $true }
            }
            $rows.Add([pscustomobject]$row)
        }
        if ($status -eq 'Read' -and $rows.Count -eq 0) { $status = 'Empty' }
        if ($missing.Count -gt 0) { $note = ("The site returned no property named: $((@($missing.Keys) | Sort-Object) -join ', '). Those columns are empty. " + $note).Trim() }
        $listings.Add([pscustomobject]@{
                Key = $entry.Key; Group = $entry.Group; GroupTitle = $script:SctInventoryGroup[$entry.Group]; Title = $entry.Title
                Why = $entry.Why; Status = $status; Note = $note; Columns = $columns; Rows = $rows.ToArray(); Data = $data.ToArray()
            })
    }
    Write-Progress -Activity 'Reading the site for its documentation' -Completed
    [pscustomobject]@{
        PSTypeName = 'SccmToolkit.SiteInventory'
        Tool       = 'SccmToolkit'
        Version    = [string]$MyInvocation.MyCommand.Module.Version
        SiteCode   = $SiteCode
        ReadAt     = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        Listings   = $listings.ToArray()
    }
}

function Export-SctSiteInventory {
    <#
    .SYNOPSIS
    Writes the site documentation: a front page, one page per group, and a data file and a CSV file per listing.
    .DESCRIPTION
    Takes what Get-SctSiteInventory read and writes, into -Path:
      index.html                     the front page: every listing, how many rows, and whether it could be read
      rebuild-in-intune.html         what must be rebuilt in Intune
      who-gets-what.html             collections, deployments, client settings
      windows-updates.html           update point, update groups, rules
      the-site.html                  sites, roles, boundaries, administrators, history
      data\<listing>.csv             the columns shown on the page, for Excel: the work lists of a migration
      data\<listing>.json            EVERY property the site returned for that listing
      site-inventory.json            the whole inventory in one file

    The pages show the fields a person needs to rebuild or decide; nothing read is thrown away, it is in the data
    files (maintainer's choice, 2026-12-10). Pages are self-contained HTML: no scripts, no external files. All text
    from the site is HTML-encoded. It reads nothing from the site.
    .PARAMETER Inventory
    The object from Get-SctSiteInventory. Accepts the pipeline.
    .PARAMETER Path
    Folder to write into. Created when missing.
    .PARAMETER Title
    Heading of the front page.
    .EXAMPLE
    Get-SctSiteInventory | Export-SctSiteInventory -Path .\Output\documentation
    .OUTPUTS
    One object: Folder, Index, Files (names written) and the number of listings read, empty and not read.
    .NOTES
    The files name servers, accounts, applications and collections of a site, and command lines that can carry keys
    or passwords. Keep them out of public places and out of GitHub. Not yet written from a real site.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)] $Inventory,
        [Parameter(Mandatory = $true)][string] $Path,
        [string] $Title = 'Configuration Manager site documentation'
    )
    process {
        $folder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
        $dataFolder = Join-Path $folder 'data'
        [void](New-Item -ItemType Directory -Path $dataFolder -Force)
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
        $pageName = @{ Rebuild = 'rebuild-in-intune.html'; Assign = 'who-gets-what.html'; Updates = 'windows-updates.html'; Site = 'the-site.html' }
        $style = '<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b}h1{font-size:1.6rem}h2{font-size:1.2rem;margin-top:2rem}table{border-collapse:collapse;width:100%}th,td{border:1px solid #d0d0d0;padding:.3rem .5rem;text-align:left;vertical-align:top;font-size:.85rem;word-break:break-word}th{background:#f3f3f3}.note{color:#555;font-size:.85rem}.NotRead{color:#5c2e91;font-weight:600}.Empty{color:#005a9e}.Read{color:#0b6a0b}</style>'
        $listings = @($Inventory.Listings)
        $files = New-Object System.Collections.Generic.List[string]
        $stamp = "Site $(& $encode $Inventory.SiteCode), read $(& $encode $Inventory.ReadAt) by SccmToolkit $(& $encode $Inventory.Version). Read-only: nothing was changed on the site. These pages name servers, accounts and software of the site; keep them out of public places."

        foreach ($listing in $listings) {
            [System.IO.File]::WriteAllText((Join-Path $dataFolder "$($listing.Key).json"), (ConvertTo-Json -InputObject @($listing.Data) -Depth 4), $utf8)
            $csv = @($listing.Rows | ConvertTo-Csv -NoTypeInformation)
            if ($csv.Count -eq 0) { $csv = @((@($listing.Columns | ForEach-Object { '"' + $_.Property + '"' }) -join ',')) }
            [System.IO.File]::WriteAllLines((Join-Path $dataFolder "$($listing.Key).csv"), [string[]]$csv, $utf8)
        }
        [System.IO.File]::WriteAllText((Join-Path $folder 'site-inventory.json'), (ConvertTo-Json -InputObject $Inventory -Depth 6), $utf8)

        foreach ($group in @('Rebuild', 'Assign', 'Updates', 'Site')) {
            $inGroup = @($listings | Where-Object { $_.Group -eq $group })
            if ($inGroup.Count -eq 0) { continue }
            $groupTitle = $script:SctInventoryGroup[$group]
            $b = New-Object System.Text.StringBuilder
            [void]$b.AppendLine("<!DOCTYPE html><html lang=`"en`"><head><meta charset=`"utf-8`"><title>$(& $encode $groupTitle)</title>$style</head><body>")
            [void]$b.AppendLine("<p class=`"note`"><a href=`"index.html`">Site documentation</a></p><h1>$(& $encode $groupTitle)</h1>")
            [void]$b.Append('<p>')
            foreach ($listing in $inGroup) { [void]$b.Append("<a href=`"#$($listing.Key)`">$(& $encode $listing.Title)</a> ($($listing.Rows.Count)) &nbsp; ") }
            [void]$b.AppendLine('</p>')
            foreach ($listing in $inGroup) {
                [void]$b.AppendLine("<h2 id=`"$($listing.Key)`">$(& $encode $listing.Title)</h2>")
                [void]$b.AppendLine("<p class=`"note`">$(& $encode $listing.Why) Files: <a href=`"data/$($listing.Key).csv`">$($listing.Key).csv</a> (these columns), <a href=`"data/$($listing.Key).json`">$($listing.Key).json</a> (every property).</p>")
                if ($listing.Note) { [void]$b.AppendLine("<p class=`"note NotRead`">$(& $encode $listing.Note)</p>") }
                if ($listing.Status -eq 'Empty') { [void]$b.AppendLine('<p>None at this site.</p>'); continue }
                if ($listing.Status -eq 'NotRead') { continue }
                [void]$b.Append('<table><thead><tr>')
                foreach ($column in $listing.Columns) { [void]$b.Append("<th>$(& $encode $column.Heading)</th>") }
                [void]$b.AppendLine('</tr></thead><tbody>')
                foreach ($row in $listing.Rows) {
                    [void]$b.Append('<tr>')
                    foreach ($column in $listing.Columns) { [void]$b.Append("<td>$(& $encode $row.($column.Property))</td>") }
                    [void]$b.AppendLine('</tr>')
                }
                [void]$b.AppendLine('</tbody></table>')
            }
            [void]$b.AppendLine("<p class=`"note`">$stamp</p></body></html>")
            [System.IO.File]::WriteAllText((Join-Path $folder $pageName[$group]), $b.ToString(), $utf8)
            $files.Add($pageName[$group])
        }

        $b = New-Object System.Text.StringBuilder
        [void]$b.AppendLine("<!DOCTYPE html><html lang=`"en`"><head><meta charset=`"utf-8`"><title>$(& $encode $Title)</title>$style</head><body>")
        [void]$b.AppendLine("<h1>$(& $encode $Title)</h1><p class=`"note`">What is at the site, object by object: the starting point of a migration plan and the record of the site before it changes. The pages show what a person needs to rebuild or decide; every property read is in the data files.</p>")
        [void]$b.AppendLine('<table><thead><tr><th>Group</th><th>Listing</th><th>Rows</th><th>Read</th><th>Why it matters for a migration</th><th>Files</th></tr></thead><tbody>')
        foreach ($listing in $listings) {
            $word = @{ Read = 'Read'; Empty = 'None at this site'; NotRead = 'Could not be read' }[[string]$listing.Status]
            [void]$b.AppendLine("<tr><td><a href=`"$($pageName[$listing.Group])`">$(& $encode $listing.GroupTitle)</a></td><td><a href=`"$($pageName[$listing.Group])#$($listing.Key)`">$(& $encode $listing.Title)</a></td><td>$($listing.Rows.Count)</td><td class=`"$($listing.Status)`">$(& $encode $word)</td><td>$(& $encode $listing.Why)</td><td><a href=`"data/$($listing.Key).csv`">csv</a> <a href=`"data/$($listing.Key).json`">json</a></td></tr>")
        }
        [void]$b.AppendLine('</tbody></table>')
        [void]$b.AppendLine('<p class="note">Not listed yet: the steps of task sequences, the membership rules of collections, the value of each client setting, maintenance window schedules, discovery method settings. None of these listings has yet been compared with the console on a live site.</p>')
        [void]$b.AppendLine("<p class=`"note`">$stamp</p></body></html>")
        $index = Join-Path $folder 'index.html'
        [System.IO.File]::WriteAllText($index, $b.ToString(), $utf8)
        [pscustomobject]@{
            Folder   = $folder
            Index    = $index
            Files    = @('index.html') + $files.ToArray() + @('site-inventory.json')
            Read     = @($listings | Where-Object { $_.Status -eq 'Read' }).Count
            Empty    = @($listings | Where-Object { $_.Status -eq 'Empty' }).Count
            NotRead  = @($listings | Where-Object { $_.Status -eq 'NotRead' }).Count
        }
    }
}

function Export-SctSiteDocumentation {
    <#
    .SYNOPSIS
    Writes a description of the site, as one JSON file and one self-contained HTML page, from the rows of a run.
    .DESCRIPTION
    DRAFT (0.14.0): first version, for the maintainer to try; its shape may change.

    The assessment answers "what needs attention". This export answers "what is there": it lays out everything the
    checks read (the Data of every row) by area, without verdict colours, as a record of the site before it changes.
    It collects first and renders second: site-documentation.json holds the same content the page shows, so another
    tool (or a later Word export) can use it without reading the site again.

    It reads nothing from the site itself. What it shows is exactly what the checks of that run read, so it grows
    whenever a check is added. Rows that could not be read are listed at the end under "Not read".
    .PARAMETER Result
    Rows from Invoke-SctAssessment or Import-SctResult.
    .PARAMETER Path
    Folder to write site-documentation.json and site-documentation.html to. Created when missing.
    .PARAMETER Title
    Heading of the page.
    .EXAMPLE
    Export-SctSiteDocumentation -Result (Import-SctResult -Path .\Output\20261207-124200\results.json) -Path .\Output\doc
    .OUTPUTS
    One object with the two file paths and the number of rows shown and not read.
    .NOTES
    The files hold the site code, server names, account names and collection names: keep them out of public places.
    Not yet run on the rows of a real site.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]] $Result,
        [Parameter(Mandatory = $true)][string] $Path,
        [string] $Title = 'Configuration Manager site documentation'
    )
    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
    $read = @($Result | Where-Object { [string]$_.Status -ne 'Investigate' -and [string]$_.Status -ne 'Skipped' })
    $notRead = @($Result | Where-Object { [string]$_.Status -eq 'Investigate' -or [string]$_.Status -eq 'Skipped' })
    # Site inventory first: it is the part a reader wants first. The other areas follow by name.
    $areas = @($read | ForEach-Object { [string]$_.Area } | Sort-Object -Unique)
    $ordered = @($areas | Where-Object { $_ -eq 'Site inventory' }) + @($areas | Where-Object { $_ -ne 'Site inventory' })
    $siteCodes = @($Result | ForEach-Object { [string](Get-SctRowValue -Row $_ -Name 'SiteCode') } | Where-Object { $_ } | Sort-Object -Unique)
    $sections = New-Object System.Collections.Generic.List[object]
    foreach ($area in $ordered) {
        $items = @($read | Where-Object { [string]$_.Area -eq $area } | Sort-Object Id | ForEach-Object {
                [pscustomobject]@{ Id = $_.Id; Name = $_.Name; Summary = $_.Summary; Source = (Get-SctRowValue -Row $_ -Name 'Source'); Verified = [bool](Get-SctRowValue -Row $_ -Name 'Verified'); Data = (Get-SctRowValue -Row $_ -Name 'Data') }
            })
        $sections.Add([pscustomobject]@{ Area = $area; Items = $items })
    }
    $document = [pscustomobject]@{
        Title     = $Title
        SiteCode  = ($siteCodes -join ', ')
        WrittenAt = (Get-Date).ToString('s')
        Sections  = $sections.ToArray()
        NotRead   = @($notRead | Sort-Object Id | ForEach-Object { [pscustomobject]@{ Id = $_.Id; Name = $_.Name; Reason = $_.Summary } })
    }
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -ItemType Directory -Path $Path -Force | Out-Null }
    $jsonPath = Join-Path $Path 'site-documentation.json'
    $htmlPath = Join-Path $Path 'site-documentation.html'
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($jsonPath, ($document | ConvertTo-Json -Depth 12), $utf8)

    $b = New-Object System.Text.StringBuilder
    [void]$b.AppendLine("<!DOCTYPE html><html lang=`"en`"><head><meta charset=`"utf-8`"><title>$(& $encode $Title)</title>")
    [void]$b.AppendLine('<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b}h1{font-size:1.6rem}h2{font-size:1.25rem;margin-top:2.2rem;border-bottom:1px solid #d0d0d0}h3{font-size:1rem;margin:1.4rem 0 .2rem}table{border-collapse:collapse;margin:.3rem 0}th,td{border:1px solid #d0d0d0;padding:.25rem .5rem;text-align:left;vertical-align:top;font-size:.85rem}th{background:#f3f3f3}table.kv th{width:16rem}.note{color:#555;font-size:.85rem}.id{color:#555;font-size:.8rem}nav a{margin-right:1rem}</style></head><body>')
    [void]$b.AppendLine("<h1>$(& $encode $Title)</h1>")
    [void]$b.AppendLine("<p class=`"note`">Site $(& $encode $document.SiteCode). Written $($document.WrittenAt) from the rows of an assessment run: $($read.Count) item(s) shown, $($notRead.Count) not read. This page records what is there; it does not judge it.</p>")
    [void]$b.Append('<nav>')
    $n = 0
    foreach ($section in $document.Sections) { $n++; [void]$b.Append("<a href=`"#s$n`">$(& $encode $section.Area)</a>") }
    [void]$b.AppendLine('</nav>')
    $n = 0
    foreach ($section in $document.Sections) {
        $n++
        [void]$b.AppendLine("<h2 id=`"s$n`">$(& $encode $section.Area)</h2>")
        foreach ($item in $section.Items) {
            $mark = ''
            if (-not $item.Verified) { $mark = ' <span class="note">(read by a check not yet confirmed against the console)</span>' }
            [void]$b.AppendLine("<h3>$(& $encode $item.Name) <span class=`"id`">$(& $encode $item.Id)</span>$mark</h3>")
            [void]$b.AppendLine("<p>$(& $encode $item.Summary)</p>")
            [void]$b.AppendLine((ConvertTo-SctDocumentHtml -Value $item.Data))
        }
    }
    if ($document.NotRead.Count -gt 0) {
        [void]$b.AppendLine('<h2>Not read</h2><table><tr><th>Id</th><th>Item</th><th>Reason</th></tr>')
        foreach ($row in $document.NotRead) { [void]$b.AppendLine("<tr><td>$(& $encode $row.Id)</td><td>$(& $encode $row.Name)</td><td>$(& $encode $row.Reason)</td></tr>") }
        [void]$b.AppendLine('</table>')
    }
    [void]$b.AppendLine('</body></html>')
    [IO.File]::WriteAllText($htmlPath, $b.ToString(), $utf8)
    [pscustomobject]@{ Json = $jsonPath; Html = $htmlPath; Shown = $read.Count; NotRead = $notRead.Count }
}

function Export-SctCombinedReport {
    <#
    .SYNOPSIS
    Writes one HTML page that puts the site's results beside the Microsoft 365 pack's results.
    .DESCRIPTION
    Reads two saved runs: the site assessment (results.json written by Invoke-SccmAssessment.ps1 or
    Export-SctResult) and the Microsoft 365 pack (results.json written by Invoke-CmMigrationPack.ps1). Nothing
    is contacted; both runs can come from different days, machines and accounts.

    The page has three parts:
      1. Side by side: for each migration topic that both sides look at (workloads, enrolled devices, join
         state, stale devices, applications, software updates, operating system deployment), the site's
         finding next to Intune's.
      2. Every site check, findings that need attention first (the same order as Export-SctHtmlReport).
      3. Every pack test, Failed and Investigate first.

    Each side keeps its own status words (the site: Pass, Warning, Fail, Info, Investigate, Skipped; the pack:
    Passed, Failed, Investigate, Skipped, Error, NotRun). The page does not translate one into the other and
    does not compute an overall verdict.

    One file, no scripts, no external files. All text from the runs is HTML-encoded. Overwrites an existing
    file. Returns the file.
    .PARAMETER SiteResultPath
    The site run: results.json from Invoke-SccmAssessment.ps1, or a file written by Export-SctResult.
    .PARAMETER PackResultPath
    The pack run: results.json from Invoke-CmMigrationPack.ps1 (a list of rows with Id, Title, Result, Severity, Detail).
    .PARAMETER Path
    File to write.
    .PARAMETER Title
    Heading and page title.
    .EXAMPLE
    Export-SctCombinedReport -SiteResultPath .\Output\20261207-114900\results.json -PackResultPath .\Output\20261207-130000\results.json -Path .\combined.html -Title 'Contoso: site and Intune'
    .OUTPUTS
    The file that was written.
    .NOTES
    Which checks are shown beside which tests is the table $script:SctPairTable near the top of the module.
    A topic is listed even when one side did not run; that side then says "not in this run".
    The page holds server names, site codes and device counts of a tenant. Keep it out of public places.
    The layout is a first version for the maintainer to react to.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $SiteResultPath,
        [Parameter(Mandatory = $true)][string] $PackResultPath,
        [Parameter(Mandatory = $true)][string] $Path,
        [string] $Title = 'Configuration Manager and Intune: combined view'
    )
    $site = @(Import-SctResult -Path $SiteResultPath)
    $packFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($PackResultPath)
    $pack = @([System.IO.File]::ReadAllText($packFile) | ConvertFrom-Json)
    # ConvertFrom-Json hands a top-level list back as one object in Windows PowerShell 5.1; flatten it.
    $pack = @($pack | ForEach-Object { $_ })
    # Since pack 0.5.0 the pack also holds the imported site checks (MP.CMMIG.9xxx). This page already shows the
    # site checks from their own results file, so those rows are left out here; otherwise each would count twice.
    $pack = @($pack | Where-Object { "$($_.Id)" -notmatch '^MP\.CMMIG\.9\d+$' })

    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
    # Pack details are markdown. Shown as plain text: bold markers dropped, line breaks kept.
    $plain = { param($text) ((& $encode (([string]$text) -replace '\*\*', '')) -replace "`r?`n", '<br>') }
    $siteRank = @{ Fail = 0; Warning = 1; Investigate = 2; Skipped = 3; Info = 4; Pass = 5 }
    $packRank = @{ Failed = 0; Investigate = 1; Error = 2; Skipped = 3; NotRun = 4; Passed = 5 }
    $priorityRank = @{ High = 0; Medium = 1; Low = 2 }
    $rankOf = { param($table, $key) if ($table.ContainsKey([string]$key)) { $table[[string]$key] } else { 9 } }

    $builder = New-Object System.Text.StringBuilder
    [void]$builder.AppendLine('<!DOCTYPE html>')
    [void]$builder.AppendLine('<html lang="en"><head><meta charset="utf-8">')
    [void]$builder.AppendLine("<title>$(& $encode $Title)</title>")
    [void]$builder.AppendLine('<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b}h1{font-size:1.6rem}h2{font-size:1.2rem;margin-top:2rem}table{border-collapse:collapse;width:100%}th,td{border:1px solid #d0d0d0;padding:.4rem .6rem;text-align:left;vertical-align:top;font-size:.9rem}th{background:#f3f3f3}.tiles span{display:inline-block;margin:0 1rem .6rem 0;padding:.4rem .8rem;border:1px solid #d0d0d0;border-radius:4px}.Fail,.Failed,.Error{color:#a4262c;font-weight:600}.Warning{color:#8a5300;font-weight:600}.Investigate{color:#5c2e91;font-weight:600}.Skipped,.NotRun{color:#005a9e;font-weight:600}.Pass,.Passed{color:#0b6a0b}.Info{color:#404040}.note{color:#555;font-size:.85rem}.id{color:#555;font-size:.8rem}</style>')
    [void]$builder.AppendLine('</head><body>')
    [void]$builder.AppendLine("<h1>$(& $encode $Title)</h1>")
    [void]$builder.AppendLine('<p class="note">Two separate runs on one page. Each side uses its own status words; nothing is translated and there is no overall score.</p>')

    [void]$builder.AppendLine('<p class="tiles"><strong>Configuration Manager site:</strong> ')
    foreach ($status in @('Fail', 'Warning', 'Investigate', 'Skipped', 'Info', 'Pass')) {
        [void]$builder.AppendLine("<span class=`"$status`">${status}: $(@($site | Where-Object { [string]$_.Status -eq $status }).Count)</span>")
    }
    [void]$builder.AppendLine('</p><p class="tiles"><strong>Microsoft 365 (Intune and Entra):</strong> ')
    foreach ($status in @('Failed', 'Investigate', 'Error', 'Skipped', 'NotRun', 'Passed')) {
        $count = @($pack | Where-Object { [string]$_.Result -eq $status }).Count
        if ($count -gt 0 -or $status -in @('Failed', 'Investigate', 'Passed')) { [void]$builder.AppendLine("<span class=`"$status`">${status}: $count</span>") }
    }
    [void]$builder.AppendLine('</p>')

    # ---- part 1: side by side ----
    [void]$builder.AppendLine('<h2>Side by side</h2>')
    [void]$builder.AppendLine('<table><thead><tr><th style="width:16%">Topic</th><th style="width:42%">Configuration Manager site</th><th style="width:42%">Microsoft 365</th></tr></thead><tbody>')
    foreach ($pair in $script:SctPairTable) {
        $siteCell = New-Object System.Text.StringBuilder
        foreach ($checkId in $pair.SiteIds) {
            $row = $site | Where-Object { [string]$_.Id -eq $checkId } | Select-Object -First 1
            if ($row) {
                [void]$siteCell.Append("<p><span class=`"$(& $encode $row.Status)`">$(& $encode $row.Status)</span> $(& $encode $row.Name) <span class=`"id`">$(& $encode $row.Id)</span><br>$(& $encode $row.Summary)</p>")
            }
            else { [void]$siteCell.Append("<p class=`"note`">$(& $encode $checkId): not in this run</p>") }
        }
        $packCell = New-Object System.Text.StringBuilder
        foreach ($testId in $pair.PackIds) {
            $row = $pack | Where-Object { [string]$_.Id -eq $testId } | Select-Object -First 1
            if ($row) {
                [void]$packCell.Append("<p><span class=`"$(& $encode $row.Result)`">$(& $encode $row.Result)</span> $(& $encode $row.Title) <span class=`"id`">$(& $encode $row.Id)</span><br>$(& $plain $row.Detail)</p>")
            }
            else { [void]$packCell.Append("<p class=`"note`">$(& $encode $testId): not in this run</p>") }
        }
        [void]$builder.AppendLine("<tr><td><strong>$(& $encode $pair.Topic)</strong></td><td>$($siteCell.ToString())</td><td>$($packCell.ToString())</td></tr>")
    }
    [void]$builder.AppendLine('</tbody></table>')

    # ---- part 2: every site check ----
    [void]$builder.AppendLine("<h2>Configuration Manager site: all $($site.Count) checks</h2>")
    [void]$builder.AppendLine('<table><thead><tr><th>Status</th><th>Priority</th><th>Check</th><th>Finding</th><th>Area</th><th>Id</th></tr></thead><tbody>')
    $siteSorted = @($site | Sort-Object -Property @{ Expression = { & $rankOf $siteRank $_.Status } }, @{ Expression = { & $rankOf $priorityRank $_.Priority } }, @{ Expression = { [string]$_.Id } })
    foreach ($row in $siteSorted) {
        [void]$builder.AppendLine("<tr><td class=`"$(& $encode $row.Status)`">$(& $encode $row.Status)</td><td>$(& $encode $row.Priority)</td><td>$(& $encode $row.Name)</td><td>$(& $encode $row.Summary)</td><td>$(& $encode $row.Area)</td><td>$(& $encode $row.Id)</td></tr>")
    }
    [void]$builder.AppendLine('</tbody></table>')

    # ---- part 3: every pack test ----
    [void]$builder.AppendLine("<h2>Microsoft 365: all $($pack.Count) tests</h2>")
    [void]$builder.AppendLine('<table><thead><tr><th>Result</th><th>Severity</th><th>Test</th><th>Detail</th><th>Id</th></tr></thead><tbody>')
    $packSorted = @($pack | Sort-Object -Property @{ Expression = { & $rankOf $packRank $_.Result } }, @{ Expression = { [string]$_.Id } })
    foreach ($row in $packSorted) {
        [void]$builder.AppendLine("<tr><td class=`"$(& $encode $row.Result)`">$(& $encode $row.Result)</td><td>$(& $encode $row.Severity)</td><td>$(& $encode $row.Title)</td><td>$(& $plain $row.Detail)</td><td>$(& $encode $row.Id)</td></tr>")
    }
    [void]$builder.AppendLine('</tbody></table>')
    [void]$builder.AppendLine("<p class=`"note`">Generated $(& $encode ((Get-Date).ToString('yyyy-MM-dd HH:mm'))) by SccmToolkit $(& $encode $MyInvocation.MyCommand.Module.Version) from two saved runs. Read-only; nothing was changed on the site or in the tenant.</p>")
    [void]$builder.AppendLine('</body></html>')
    $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    [System.IO.File]::WriteAllText($fullPath, $builder.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    Get-Item -LiteralPath $fullPath
}

# Internal helpers (Get-SctCimData, New-SctResult, Get-SctPolicyXml, Get-SctCoManagementState,
# Get-SctWorstStatus, Get-SctRowValue) are left out on purpose.
function Get-SctLeftBehind {
    <#
    .SYNOPSIS
    From an Intune pack run, lists what still ties the organisation to Configuration Manager and Active Directory.

    .DESCRIPTION
    WHO IT IS FOR: the report written after a move off Configuration Manager (scenario Intune). It answers one
    question: is anything still hanging on to the old world? The lines and their sources were chosen by the
    maintainer on 2026-12-09:

      Devices still tied to the site          test MP.CMMIG.2001 (co-managed, or Configuration Manager only)
      Devices still hybrid joined             test MP.CMMIG.3005
      Users still synchronised                test MP.CMMIG.3004
      Group Policy not carried over           tests MP.CMMIG.4014 and MP.CMMIG.4016
      Configuration Manager client installed  device check SCT.DEV.017, read from -DeviceResultPath

    HOW: no new read of the tenant. The numbers are taken from the result text of those tests, by the fixed
    wording the tests in this repository write (a unit test pins each wording). When a test did not run, ended
    as could-not-run, or its text is not recognised, the line says "Could not tell" rather than guess.

    States: Done, Still to do, Could not tell, Not checked (the client line when no device results are given).

    TO REVISIT after real runs (docs/07, item 14): whether Intune itself can show that the client is still
    installed, so the client line does not depend on the device module.

    .PARAMETER PackResult
    Rows of a pack run (Id, Result, Detail, and Recommendation when the run script wrote it).

    .PARAMETER DeviceResultPath
    Folder of the device module's result files (<computer name>.json). Optional.

    .EXAMPLE
    Get-SctLeftBehind -PackResult (Get-Content .\results.json -Raw | ConvertFrom-Json) | Format-Table Item, State, Found

    .OUTPUTS
    One object per line: Item, State, Found, WhatToDo, Source.

    .NOTES
    Not yet run on the results of a real tenant.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]] $PackResult,
        [string] $DeviceResultPath
    )
    $byId = @{}
    foreach ($row in @($PackResult)) { if ($null -ne $row -and $row.PSObject.Properties['Id']) { $byId["$($row.Id)"] = $row } }
    $get = {
        param([string] $Id, [string] $Name)
        if (-not $byId.ContainsKey($Id)) { return '' }
        $p = $byId[$Id].PSObject.Properties[$Name]
        if ($null -eq $p) { return '' }
        "$($p.Value)"
    }
    $line = {
        param([string] $Item, [string] $State, [string] $Found, [string] $WhatToDo, [string] $Source)
        [pscustomobject]@{ Item = $Item; State = $State; Found = $Found; WhatToDo = $WhatToDo; Source = $Source }
    }
    # Why a test's result cannot be used: it was not in the run, or it did not end in a judgement.
    $unusable = {
        param([string] $Id)
        if (-not $byId.ContainsKey($Id)) { return "Test $Id is not in these results." }
        $result = & $get $Id 'Result'
        if ($result -in @('Error', 'NotRun')) { return "Test $Id ended as $result." }
        if ((& $get $Id 'Detail') -match 'could not run') { return "Test $Id could not read what it needs; its own row says why." }
        ''
    }
    $out = New-Object System.Collections.Generic.List[object]

    # 1. Devices still tied to the site (2001)
    $id = 'MP.CMMIG.2001'; $item = 'Devices still tied to the site'; $why = & $unusable $id; $detail = & $get $id 'Detail'
    if ($why) { $out.Add((& $line $item 'Could not tell' $why '' $id)) }
    elseif ($detail -match 'co-managed\) \| (\d+)' ) {
        $co = [int]$Matches[1]; $attached = 0
        if ($detail -match 'tenant attach \| (\d+)') { $attached = [int]$Matches[1] }
        if (($co + $attached) -eq 0) { $out.Add((& $line $item 'Done' 'No Windows device in Intune is co-managed or managed by Configuration Manager only.' '' $id)) }
        else { $out.Add((& $line $item 'Still to do' "$co co-managed and $attached managed by Configuration Manager only (seen through tenant attach)." 'Move the remaining workloads of co-managed devices to Intune, enrol the devices Configuration Manager still manages alone, then remove the client. The site cannot be retired while either number is above zero.' $id)) }
    }
    else { $out.Add((& $line $item 'Could not tell' "The text of test $id was not recognised." '' $id)) }

    # 2. Devices still hybrid joined (3005)
    $id = 'MP.CMMIG.3005'; $item = 'Devices still hybrid joined'; $why = & $unusable $id; $detail = & $get $id 'Detail'; $result = & $get $id 'Result'
    if ($why) { $out.Add((& $line $item 'Could not tell' $why '' $id)) }
    elseif ($result -eq 'Passed') { $out.Add((& $line $item 'Done' 'No enabled Windows device is Microsoft Entra hybrid joined.' '' $id)) }
    elseif ($detail -match '^(\d+) of (\d+) enabled Windows devices') { $out.Add((& $line $item 'Still to do' "$($Matches[1]) of $($Matches[2]) enabled Windows devices are Microsoft Entra hybrid joined." (& $get $id 'Recommendation') $id)) }
    elseif ($result -eq 'Skipped') { $out.Add((& $line $item 'Could not tell' 'Microsoft Entra ID holds no enabled Windows device objects, so there was nothing to judge.' '' $id)) }
    else { $out.Add((& $line $item 'Could not tell' "The text of test $id was not recognised." '' $id)) }

    # 3. Users still synchronised (3004)
    $id = 'MP.CMMIG.3004'; $item = 'Users still synchronised from Active Directory'; $why = & $unusable $id; $detail = & $get $id 'Detail'
    if ($why) { $out.Add((& $line $item 'Could not tell' $why '' $id)) }
    elseif ($detail -match 'Users synchronised from Active Directory \| (\d+)') {
        $users = [int]$Matches[1]
        if ($users -eq 0) { $out.Add((& $line $item 'Done' 'No user is synchronised from Active Directory.' '' $id)) }
        else { $out.Add((& $line $item 'Still to do' "$users user(s) are synchronised from Active Directory." 'These accounts are still managed in Active Directory. Retiring Active Directory means converting them to cloud accounts first. If the organisation keeps Active Directory on purpose, this line stays as it is.' $id)) }
    }
    else { $out.Add((& $line $item 'Could not tell' "The text of test $id was not recognised." '' $id)) }

    # 4. Group Policy not carried over (4014 and 4016)
    $id = 'MP.CMMIG.4014'; $item = 'Group Policy not carried over'; $why = & $unusable $id; $detail = & $get $id 'Detail'; $source = 'MP.CMMIG.4014, MP.CMMIG.4016'
    if ($why) { $out.Add((& $line $item 'Could not tell' $why '' $source)) }
    elseif ($detail -match '^No Group Policy object has been imported') { $out.Add((& $line $item 'Could not tell' 'No Group Policy object has been imported into Group Policy analytics, so Intune cannot say what is left. An organisation with no Group Policy at all can ignore this line.' (& $get $id 'Recommendation') $source)) }
    else {
        $id2 = 'MP.CMMIG.4016'; $why2 = & $unusable $id2; $detail2 = & $get $id2 'Detail'
        if ($why2) { $out.Add((& $line $item 'Could not tell' $why2 '' $source)) }
        elseif ($detail2 -match '^Intune supports every setting') { $out.Add((& $line $item 'Done' 'Every setting in the imported Group Policy objects has an Intune equivalent. (Whether each has been configured in Intune is not read.)' '' $source)) }
        elseif ($detail2 -match '^(\d+) setting\(s\) in (\d+) of (\d+) imported') { $out.Add((& $line $item 'Still to do' "$($Matches[1]) setting(s) in $($Matches[2]) of $($Matches[3]) imported Group Policy object(s) have no Intune equivalent." 'Decide for each setting: no longer needed, covered another way (a script, a Win32 app, a custom profile), or a reason to keep some devices on Group Policy for now.' $source)) }
        else { $out.Add((& $line $item 'Could not tell' "The text of test $id2 was not recognised." '' $source)) }
    }

    # 5. Configuration Manager client still installed (device check SCT.DEV.017)
    $item = 'Configuration Manager client still installed'; $source = 'SCT.DEV.017 (device module)'
    if (-not $DeviceResultPath) {
        $out.Add((& $line $item 'Not checked' 'No device results were given. Intune was not asked; this line comes from the device module.' 'Run the device module on the devices (docs/10-device-checks.md) and give the folder of its result files.' $source))
    }
    elseif (-not (Test-Path -LiteralPath $DeviceResultPath)) { throw "Folder not found: $DeviceResultPath" }
    else {
        $devices = 0; $installed = 0; $leftovers = 0
        foreach ($file in @(Get-ChildItem -LiteralPath $DeviceResultPath -Filter '*.json' -File)) {
            try { $doc = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json } catch { continue }
            if ($null -eq $doc -or $null -eq $doc.PSObject.Properties['Results']) { continue }
            $row = @(@($doc.Results) | Where-Object { "$($_.Id)" -eq 'SCT.DEV.017' }) | Select-Object -First 1
            if ($null -eq $row) { continue }
            $devices++
            if ("$($row.Status)" -eq 'Info') { $installed++ }
            elseif ("$($row.Status)" -eq 'Warning') { $leftovers++ }
        }
        if ($devices -eq 0) { $out.Add((& $line $item 'Could not tell' 'No device result file in the folder holds check SCT.DEV.017.' '' $source)) }
        elseif (($installed + $leftovers) -eq 0) { $out.Add((& $line $item 'Done' "None of the $devices device(s) that reported has the client or its leftovers. Devices that did not report are not counted." '' $source)) }
        else { $out.Add((& $line $item 'Still to do' "Of $devices device(s) that reported: the client is installed on $installed, and $leftovers more have leftovers of it." 'Remove the client with the device module (RemoveClient and its clean-up changes, only when named), after the device is managed by Intune.' $source)) }
    }
    $out.ToArray()
}

function Export-SctIntuneReport {
    <#
    .SYNOPSIS
    Writes one HTML page from the Maester pack's results: the Intune and Microsoft Entra side alone.

    .DESCRIPTION
    WHO IT IS FOR: the third reporting scenario the maintainer named on 2026-12-08: an organisation that has
    finished moving off Configuration Manager, or wants the Microsoft 365 side without a site. (The other two:
    a site alone, Export-SctHtmlReport; site and Intune together while co-managed, Export-SctCombinedReport.)

    READS: the results.json that Invoke-CmMigrationPack.ps1 writes (rows with Id, Title, Result, Severity,
    Detail). Rows MP.CMMIG.9xxx (imported site checks) are left out: this page is about the tenant.

    THE PAGE: counts per result; with -IncludeLeftBehind, "Left behind" (Get-SctLeftBehind: what still ties the
    organisation to Configuration Manager and Active Directory); "What needs attention" (Failed, then
    Investigate, most severe first, with "What to do" when the results carry a Recommendation); then every
    test under its theme. Maester's own words are kept: Passed, Failed, Investigate, Skipped, Error, NotRun.
    No score is calculated.

    .PARAMETER PackResultPath
    The pack run's results.json.

    .PARAMETER Path
    The HTML file to write.

    .PARAMETER Title
    The page's heading.

    .PARAMETER IncludeLeftBehind
    Add the "Left behind" section. Meant for the report after the move; while co-managed every line would
    read "Still to do".

    .PARAMETER DeviceResultPath
    Folder of the device module's result files, for the "client still installed" line of "Left behind".

    .EXAMPLE
    Export-SctIntuneReport -PackResultPath .\Output\20261208-130000\results.json -Path .\intune.html

    .EXAMPLE
    Export-SctIntuneReport -PackResultPath .\results.json -Path .\intune.html -IncludeLeftBehind -DeviceResultPath \\server\share\DeviceResults

    .OUTPUTS
    The file written.

    .NOTES
    First version, built to be changed once real runs have been seen (docs/17-report-scenarios.md).
    Not yet run on the results of a real tenant.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string] $PackResultPath,
        [Parameter(Mandatory = $true)][string] $Path,
        [string] $Title = 'Intune and Microsoft Entra readiness',
        [switch] $IncludeLeftBehind,
        [string] $DeviceResultPath
    )
    $packFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($PackResultPath)
    if (-not (Test-Path -LiteralPath $packFile)) { throw "Pack results file not found: $packFile" }
    $pack = @([System.IO.File]::ReadAllText($packFile) | ConvertFrom-Json)
    # ConvertFrom-Json hands a top-level list back as one object in Windows PowerShell 5.1; flatten it.
    $pack = @($pack | ForEach-Object { $_ })
    $pack = @($pack | Where-Object { "$($_.Id)" -notmatch '^MP\.CMMIG\.9\d+$' })

    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }
    $plain = { param($text) ((& $encode (([string]$text) -replace '\*\*', '')) -replace "`r?`n", '<br>') }
    $resultRank = @{ Failed = 0; Investigate = 1; Error = 2; Skipped = 3; NotRun = 4; Passed = 5 }
    $severityRank = @{ Critical = 0; High = 1; Medium = 2; Low = 3; Info = 4 }
    $rankOf = { param($table, $key) if ($table.ContainsKey([string]$key)) { $table[[string]$key] } else { 9 } }
    # The pack's themes, by the first digit of the test number (its README has the same table).
    $themes = @(
        [pscustomobject]@{ Digit = '1'; Name = 'Can Windows devices enrol' }
        [pscustomobject]@{ Digit = '2'; Name = 'Co-management as Intune sees it' }
        [pscustomobject]@{ Digit = '3'; Name = 'Join state and identity' }
        [pscustomobject]@{ Digit = '4'; Name = 'Does Intune hold a replacement for what the site did' }
    )

    $b = New-Object System.Text.StringBuilder
    [void]$b.AppendLine('<!DOCTYPE html>')
    [void]$b.AppendLine('<html lang="en"><head><meta charset="utf-8">')
    [void]$b.AppendLine("<title>$(& $encode $Title)</title>")
    [void]$b.AppendLine('<style>body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#1b1b1b}h1{font-size:1.6rem}h2{font-size:1.2rem;margin-top:2rem}table{border-collapse:collapse;width:100%}th,td{border:1px solid #d0d0d0;padding:.4rem .6rem;text-align:left;vertical-align:top;font-size:.9rem}th{background:#f3f3f3}.tiles span{display:inline-block;margin:0 1rem .6rem 0;padding:.4rem .8rem;border:1px solid #d0d0d0;border-radius:4px}.Failed,.Error{color:#a4262c;font-weight:600}.Investigate{color:#5c2e91;font-weight:600}.Skipped,.NotRun{color:#005a9e;font-weight:600}.Passed,.Done{color:#0b6a0b}.Done{font-weight:600}.Stilltodo{color:#a4262c;font-weight:600}.Couldnottell{color:#5c2e91;font-weight:600}.Notchecked{color:#005a9e;font-weight:600}.note{color:#555;font-size:.85rem}.id{color:#555;font-size:.8rem}</style>')
    [void]$b.AppendLine('</head><body>')
    [void]$b.AppendLine("<h1>$(& $encode $Title)</h1>")
    [void]$b.AppendLine("<p class=`"note`">What Intune and Microsoft Entra ID show, from one read-only run of the Maester pack. $($pack.Count) tests. Nothing was changed.</p>")
    [void]$b.Append('<p class="tiles">')
    foreach ($status in @('Failed', 'Investigate', 'Error', 'Skipped', 'NotRun', 'Passed')) {
        $count = @($pack | Where-Object { [string]$_.Result -eq $status }).Count
        if ($count -gt 0 -or $status -in @('Failed', 'Investigate', 'Passed')) { [void]$b.Append("<span class=`"$status`">${status}: $count</span>") }
    }
    [void]$b.AppendLine('</p>')

    # Markdown links in a recommendation become real links; everything else is encoded.
    $rich = {
        param($text)
        $html = & $plain $text
        [regex]::Replace($html, '\[([^\]]+)\]\((https://[^\s)]+)\)', '<a href="$2">$1</a>')
    }
    if ($IncludeLeftBehind) {
        $leftArgs = @{ PackResult = $pack }
        if ($DeviceResultPath) { $leftArgs['DeviceResultPath'] = $DeviceResultPath }
        [void]$b.AppendLine('<h2>Left behind</h2>')
        [void]$b.AppendLine('<p class="note">Is anything still hanging on to Configuration Manager or Active Directory? Each line is taken from a test further down. "Could not tell" means the test could not answer, not that all is well.</p>')
        [void]$b.AppendLine('<table><thead><tr><th>Item</th><th>State</th><th>What was found</th><th>What to do</th><th>From</th></tr></thead><tbody>')
        foreach ($left in @(Get-SctLeftBehind @leftArgs)) {
            [void]$b.AppendLine("<tr><td>$(& $encode $left.Item)</td><td class=`"$(($left.State) -replace ' ', '')`">$(& $encode $left.State)</td><td>$(& $plain $left.Found)</td><td>$(& $rich $left.WhatToDo)</td><td class=`"id`">$(& $encode $left.Source)</td></tr>")
        }
        [void]$b.AppendLine('</tbody></table>')
    }
    $hasAdvice = @($pack | Where-Object { $null -ne $_.PSObject.Properties['Recommendation'] -and "$($_.Recommendation)" }).Count -gt 0

    [void]$b.AppendLine('<h2>What needs attention</h2>')
    $attention = @($pack | Where-Object { [string]$_.Result -in @('Failed', 'Investigate', 'Error') } |
            Sort-Object -Property @{ Expression = { & $rankOf $resultRank $_.Result } }, @{ Expression = { & $rankOf $severityRank $_.Severity } }, @{ Expression = { [string]$_.Id } })
    if ($attention.Count -eq 0) { [void]$b.AppendLine('<p>No test ended as Failed, Investigate or Error.</p>') }
    else {
        [void]$b.AppendLine('<p class="note">Failed: the test read the tenant and found something to fix. Investigate: a person has to look, either because the answer depends on your plans or because the test could not read what it needed (the text says which).</p>')
        $adviceHead = ''
        if ($hasAdvice) { $adviceHead = '<th>What to do</th>' }
        [void]$b.AppendLine("<table><thead><tr><th>Result</th><th>Severity</th><th>Test</th><th>What was found</th>$adviceHead</tr></thead><tbody>")
        foreach ($row in $attention) {
            $adviceCell = ''
            if ($hasAdvice) {
                $advice = ''
                if ($null -ne $row.PSObject.Properties['Recommendation']) { $advice = "$($row.Recommendation)" }
                $adviceCell = "<td>$(& $rich $advice)</td>"
            }
            [void]$b.AppendLine("<tr><td class=`"$(& $encode $row.Result)`">$(& $encode $row.Result)</td><td>$(& $encode $row.Severity)</td><td>$(& $encode $row.Title)<br><span class=`"id`">$(& $encode $row.Id)</span></td><td>$(& $plain $row.Detail)</td>$adviceCell</tr>")
        }
        [void]$b.AppendLine('</tbody></table>')
    }

    foreach ($theme in $themes) {
        $rows = @($pack | Where-Object { "$($_.Id)" -match ('^MP\.CMMIG\.' + $theme.Digit + '\d+$') } |
                Sort-Object -Property @{ Expression = { & $rankOf $resultRank $_.Result } }, @{ Expression = { [string]$_.Id } })
        if ($rows.Count -eq 0) { continue }
        [void]$b.AppendLine("<h2>$(& $encode $theme.Name)</h2>")
        [void]$b.AppendLine('<table><thead><tr><th>Result</th><th>Severity</th><th>Test</th><th>Detail</th><th>Id</th></tr></thead><tbody>')
        foreach ($row in $rows) {
            [void]$b.AppendLine("<tr><td class=`"$(& $encode $row.Result)`">$(& $encode $row.Result)</td><td>$(& $encode $row.Severity)</td><td>$(& $encode $row.Title)</td><td>$(& $plain $row.Detail)</td><td class=`"id`">$(& $encode $row.Id)</td></tr>")
        }
        [void]$b.AppendLine('</tbody></table>')
    }
    $other = @($pack | Where-Object { "$($_.Id)" -notmatch '^MP\.CMMIG\.[1-4]\d+$' })
    if ($other.Count -gt 0) {
        [void]$b.AppendLine('<h2>Other tests</h2><table><thead><tr><th>Result</th><th>Severity</th><th>Test</th><th>Detail</th><th>Id</th></tr></thead><tbody>')
        foreach ($row in $other) {
            [void]$b.AppendLine("<tr><td class=`"$(& $encode $row.Result)`">$(& $encode $row.Result)</td><td>$(& $encode $row.Severity)</td><td>$(& $encode $row.Title)</td><td>$(& $plain $row.Detail)</td><td class=`"id`">$(& $encode $row.Id)</td></tr>")
        }
        [void]$b.AppendLine('</tbody></table>')
    }
    [void]$b.AppendLine("<p class=`"note`">Generated $(& $encode ((Get-Date).ToString('yyyy-MM-dd HH:mm'))) by SccmToolkit $(& $encode $MyInvocation.MyCommand.Module.Version). This page names policies and counts devices of the tenant; keep it out of public places. None of these tests has yet been proven against a production tenant.</p>")
    [void]$b.AppendLine('</body></html>')
    $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    [System.IO.File]::WriteAllText($fullPath, $b.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    Get-Item -LiteralPath $fullPath
}

Export-ModuleMember -Function Invoke-SctAssessment, Get-SctCheck, Get-SctSiteCode, Get-SctSupportTable,
    ConvertFrom-SctCoMgmtWorkloadFlag, Test-SctSiteVersion, Test-SctSiteBackupTask, Test-SctCoManagement,
    Test-SctClientPush, Test-SctClientPushAccount, Test-SctNetworkAccessAccount, Test-SctDiscoveryMethod,
    Test-SctInactiveClient, Test-SctClientOperatingSystem, Test-SctSoftwareUpdatePoint, Test-SctApplication,
    Test-SctTaskSequence, Test-SctCoMgmtWorkload, Test-SctCoManagedDevice, Test-SctDeviceJoinState,
    Test-SctCloudManagementGateway, Test-SctPxePassword, Test-SctBootImageCommandSupport, Test-SctAdministrator,
    Test-SctForest, Test-SctComponentStatus, Test-SctSiteSystemStatus, Test-SctUpdateSync, Test-SctBoundaryWithoutGroup,
    Test-SctAccess, Test-SctSiteServerDisk, Test-SctSiteServerAdministrator,
    Test-SctClientCommunication, Test-SctUpdateBasedClientInstall, Test-SctDiscoveryAccount, Test-SctUpdatePointConnection,
    Test-SctCloudClientSetting, Test-SctMaintenanceTask,
    Test-SctActiveDirectoryPublishing, Test-SctClientVersion, Test-SctHierarchy, Test-SctSiteSystemRole, Test-SctProviderAndDatabase,
    Test-SctCollection, Test-SctClientSetting, Test-SctConfigurationBaseline, Test-SctOsDeploymentContent, Test-SctEntraConnection,
    Test-SctDistributionPoint, Test-SctThirdPartyUpdateCatalog, Test-SctAntimalwarePolicy, Test-SctRunScript,
    Test-SctSigningAndEncryption, Test-SctUpdateClientSetting, Test-SctReportingPoint,
    Test-SctBoundaryGroup, Test-SctIncrementalCollection, Test-SctCollectionVariable, Test-SctAutoDeploymentRule, Test-SctPackage, Test-SctDeployment, Test-SctContentDistribution,
    Export-SctResult, Import-SctResult, Compare-SctResult, Export-SctHtmlReport, Export-SctCombinedReport, Export-SctIntuneReport, Get-SctLeftBehind, Get-SctSiteInventory, Export-SctSiteInventory, Export-SctSiteDocumentation, Export-SctVerificationSheet, Export-SctApplicationInventory
