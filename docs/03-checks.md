# Check reference

Every check in the module, in the order `Invoke-SctAssessment` runs them. This page is generated from the same text as the help inside the module (`Get-Help Test-SctSiteVersion -Full`); when a check changes, change its help and this page together.

How to read an entry:

- **Reads**: the SMS Provider class and properties the check queries. Nothing else is touched.
- **Decides**: how the status is chosen. Status words are explained in [02-using.md](02-using.md#what-the-status-words-mean).
- **Why**: why the answer matters for a move to co-management or to Intune only.
- **Data source**: `Documented` means Microsoft documents the class and properties. `Undocumented` means the check reads site settings Microsoft does not document, so its names came from general knowledge of the product or from what community tools read.
- **Verified on a live site**: "Yes, on <version>" means the check's result was compared with the Configuration Manager console on a live site of that version and matched. As of 2026-12-07 five checks are verified (SCT.OPS.001, SCT.CLOUD.004, SCT.CLIENT.001, SCT.CLIENT.003 and SCT.CLIENT.004, on 2603); the rest ran on a live site without error but have not been compared with the console. See [07-status-and-roadmap.md](07-status-and-roadmap.md).

## Summary

| Id | Check | Area | Priority | Data source | Command |
|---|---|---|---|---|---|
| SCT.SITE.001 | Site version is in support | Site | Medium | Documented | `Test-SctSiteVersion` |
| SCT.SITE.002 | Site backup task is enabled | Site | High | Documented | `Test-SctSiteBackupTask` |
| SCT.COMGMT.001 | Co-management is configured | Co-management | High | Undocumented | `Test-SctCoManagement` |
| SCT.COMGMT.002 | Co-management workloads on Intune | Co-management | High | Undocumented | `Test-SctCoMgmtWorkload` |
| SCT.COMGMT.005 | Clients enrolled in Intune | Co-management | High | Undocumented | `Test-SctCoManagedDevice` |
| SCT.JOIN.001 | Device join state | Identity | High | Undocumented | `Test-SctDeviceJoinState` |
| SCT.CLOUD.001 | Cloud management gateway in use | Cloud attach | High | Undocumented | `Test-SctCloudManagementGateway` |
| SCT.CLIENT.001 | Automatic client push is off | Client deployment | High | Undocumented | `Test-SctClientPush` |
| SCT.CLIENT.003 | Client push installation accounts | Client deployment | High | Undocumented | `Test-SctClientPushAccount` |
| SCT.ACCT.001 | Network access accounts | Accounts | High | Undocumented | `Test-SctNetworkAccessAccount` |
| SCT.DISC.001 | Discovery methods that are enabled | Discovery | High | Undocumented | `Test-SctDiscoveryMethod` |
| SCT.CLIENT.002 | Inactive clients are within the limit | Client health | Medium | Documented | `Test-SctInactiveClient` |
| SCT.CLIENT.006 | Servers and workstations among clients | Client deployment | High | Documented | `Test-SctClientOperatingSystem` |
| SCT.SUP.001 | Software update points in use | Software updates | High | Documented | `Test-SctSoftwareUpdatePoint` |
| SCT.REPL.001 | Applications to replace | Content to replace | High | Documented | `Test-SctApplication` |
| SCT.REPL.003 | Task sequences to replace | Content to replace | High | Documented | `Test-SctTaskSequence` |
| SCT.OPS.001 | Site components are healthy | Site operations | Medium | Documented | `Test-SctComponentStatus` |
| SCT.OPS.002 | Site system roles are healthy | Site operations | Medium | Documented | `Test-SctSiteSystemStatus` |
| SCT.OPS.003 | Software update synchronization succeeds | Software updates | Medium | Documented | `Test-SctUpdateSync` |
| SCT.OPS.004 | Boundaries belong to a boundary group | Site operations | Low | Documented | `Test-SctBoundaryWithoutGroup` |
| SCT.SEC.001 | PXE distribution points have a password | Security | Medium | Undocumented | `Test-SctPxePassword` |
| SCT.SEC.002 | Boot images have command support off | Security | Medium | Documented | `Test-SctBootImageCommandSupport` |
| SCT.SEC.003 | Administrative users | Security | Medium | Documented | `Test-SctAdministrator` |
| SCT.SEC.004 | Forests managed by the hierarchy | Security | Medium | Undocumented | `Test-SctForest` |
| SCT.BG.001 | Boundary groups have boundaries and site systems | Site operations | Low | Documented | `Test-SctBoundaryGroup` |
| SCT.COLL.001 | Incrementally updated collections are within the limit | Site operations | Low | Documented | `Test-SctIncrementalCollection` |
| SCT.COLL.002 | Collections that carry variables | Security | Medium | Documented | `Test-SctCollectionVariable` |
| SCT.SUP.002 | Automatic deployment rules | Software updates | Medium | Documented | `Test-SctAutoDeploymentRule` |
| SCT.REPL.010 | Packages to replace | Content to replace | High | Documented | `Test-SctPackage` |
| SCT.REPL.012 | Deployments by type | Content to replace | Medium | Documented | `Test-SctDeployment` |
| SCT.OPS.005 | Content is distributed without errors | Site operations | Medium | Documented | `Test-SctContentDistribution` |
| SCT.SRV.001 | Site server disks have free space | Site server | Medium | Documented | `Test-SctSiteServerDisk` |
| SCT.SRV.002 | Local administrators of the site server | Site server | Medium | Documented | `Test-SctSiteServerAdministrator` |
| SCT.CLOUD.004 | Client communication uses HTTPS or Enhanced HTTP | Cloud attach | High | Undocumented | `Test-SctClientCommunication` |
| SCT.CLIENT.004 | Software update-based client installation is off | Client deployment | High | Undocumented | `Test-SctUpdateBasedClientInstall` |
| SCT.ACCT.002 | Active Directory discovery accounts | Accounts | Medium | Undocumented | `Test-SctDiscoveryAccount` |
| SCT.SUP.003 | Software update points use SSL to WSUS | Software updates | Medium | Undocumented | `Test-SctUpdatePointConnection` |
| SCT.JOIN.002 | Cloud services in the default client settings | Identity | Medium | Undocumented | `Test-SctCloudClientSetting` |
| SCT.SITE.003 | Site maintenance tasks | Site | Low | Documented | `Test-SctMaintenanceTask` |
| SCT.CLIENT.005 | Site and client install properties published to AD DS | Client deployment | Medium | Undocumented | `Test-SctActiveDirectoryPublishing` |
| SCT.CLIENT.007 | Client versions in use | Client deployment | Low | Documented | `Test-SctClientVersion` |
| SCT.INV.001 | Sites in the hierarchy | Site inventory | Medium | Documented | `Test-SctHierarchy` |
| SCT.INV.002 | Site systems and their roles | Site inventory | Medium | Documented | `Test-SctSiteSystemRole` |
| SCT.INV.005 | SMS Providers and site database server | Site inventory | Medium | Undocumented | `Test-SctProviderAndDatabase` |
| SCT.REPL.007 | Collections and maintenance windows | Content to replace | Medium | Documented | `Test-SctCollection` |
| SCT.REPL.008 | Custom client settings | Content to replace | Medium | Documented | `Test-SctClientSetting` |
| SCT.REPL.004 | Configuration baselines to replace | Content to replace | Medium | Documented | `Test-SctConfigurationBaseline` |
| SCT.REPL.011 | Boot images, operating system images and driver packages | Content to replace | Low | Documented | `Test-SctOsDeploymentContent` |
| SCT.CLOUD.003 | Microsoft Entra tenants and app registrations connected to the site | Cloud attach | Medium | Undocumented | `Test-SctEntraConnection` |
| SCT.INV.003 | Distribution points and PXE | Site inventory | Medium | Documented | `Test-SctDistributionPoint` |
| SCT.REPL.006 | Third-party software update catalogs | Content to replace | Medium | Undocumented | `Test-SctThirdPartyUpdateCatalog` |
| SCT.REPL.013 | Scripts in the Run Scripts library | Content to replace | Medium | Documented | `Test-SctRunScript` |
| SCT.REPL.009 | Endpoint Protection and antimalware policies | Content to replace | Medium | Documented | `Test-SctAntimalwarePolicy` |
| SCT.SEC.005 | Signing and encryption are required | Security | Medium | Undocumented | `Test-SctSigningAndEncryption` |
| SCT.SUP.004 | Software updates in the default client settings | Software updates | Medium | Undocumented | `Test-SctUpdateClientSetting` |
| SCT.INV.007 | Reporting services point and custom reports | Site inventory | Low | Documented | `Test-SctReportingPoint` |

## SCT.SITE.001 Site version is in support

`Test-SctSiteVersion` | Area: Site | Priority: Medium | Data source: Documented | Verified on a live site: No

Reads the site version and reports whether Microsoft still supports it.

- **Reads**: SMS_Site (Version, BuildNumber) for the site.
- **Decides**: looks the build number up in the support table (Get-SctSupportTable). Fail = past its support end date, or an old build that is not in the table. Warning = support ends within -WarnDays. Pass = supported. Info = the build is newer than the table (update the table). Investigate = the site was not returned.
- **Why**: an unsupported site no longer gets security or quality fixes from Microsoft.
- **Settings you can change**: `-WarnDays`: Days before the support end date at which the check starts to warn. Default 90: this toolkit's convention, not a Microsoft number. `-AsOf`: Date to judge against. Default: today. Exists so tests give the same answer on any day.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/manage/updates#baseline-and-update-versions

## SCT.SITE.002 Site backup task is enabled

`Test-SctSiteBackupTask` | Area: Site | Priority: High | Data source: Documented | Verified on a live site: No

Reports whether the built-in site backup maintenance task is enabled.

- **Reads**: SMS_SCI_SQLTask, the task named "Backup SMS Site Server" (Enabled).
- **Decides**: Pass when enabled. Warning when off (the site may be backed up by SQL Server instead; confirm). Investigate when the task is not found.
- **Why**: a migration changes the site; you want a way back before you start.
- **Note**: An enabled task does not prove that the last backup succeeded.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/manage/backup-and-recovery

## SCT.COMGMT.001 Co-management is configured

`Test-SctCoManagement` | Area: Co-management | Priority: High | Data source: Undocumented | Verified on a live site: No

Reports whether co-management is configured at the site.

- **Reads**: SMS_ConfigurationPolicy rows whose name starts with CoMgmtSettings (CoMgmtSettingsProd is production; the others are pilot policies) and whether each is assigned.
- **Decides**: always Info. Says not configured, configured for production, or policies exist but production is not assigned.
- **Why**: co-management is the bridge to Intune; everything else in a move to Intune builds on it.
- **Note**: NOT VERIFIED: the policy names are not documented by Microsoft. Returns little until a tenant is attached.
- **Note**: Workload slider positions are read by Test-SctCoMgmtWorkload.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/comanage/how-to-enable

## SCT.COMGMT.002 Co-management workloads on Intune

`Test-SctCoMgmtWorkload` | Area: Co-management | Priority: High | Data source: Undocumented | Verified on a live site: No

Reads which co-management workloads are switched to Intune for production.

- **Reads**: the definition XML of policy CoMgmtSettingsProd. Takes every Rule in it (name and constant value), picks the rule whose name contains "Workload", or the third rule when none does, and decodes its number with ConvertFrom-SctCoMgmtWorkloadFlag.
- **Decides**: Pass when all seven workloads are on Intune. Info when none or some are (lists them). Info when no production policy exists. Investigate when the number cannot be read.
- **Why**: a workload still on Configuration Manager stops working when the client is removed.
- **Note**: NOT VERIFIED: the policy layout is not documented. Data.Rules returns every rule found, so the layout can
- **Note**: be confirmed on a live site and this check corrected.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/comanage/how-to-switch-workloads

## SCT.COMGMT.005 Clients enrolled in Intune

`Test-SctCoManagedDevice` | Area: Co-management | Priority: High | Data source: Undocumented | Verified on a live site: No

Counts clients that report a co-management state and how many of them are enrolled in Intune.

- **Reads**: SMS_Client_ComanagementState (MDMEnrolled, ComgmtPolicyPresent).
- **Decides**: always Info, with the counts.
- **Why**: a client that is not enrolled in Intune is unmanaged the moment its Configuration Manager client is removed.
- **Note**: NOT VERIFIED: data source is not documented by Microsoft. Returns nothing until co-management is enabled.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/comanage/how-to-monitor

## SCT.JOIN.001 Device join state

`Test-SctDeviceJoinState` | Area: Identity | Priority: High | Data source: Undocumented | Verified on a live site: No

Counts clients by join state: hybrid joined, Microsoft Entra joined, or neither.

- **Reads**: SMS_Client_ComanagementState (HybridAADJoined, AADJoined).
- **Decides**: always Info, with the counts.
- **Why**: hybrid joined devices still depend on AD DS. Moving off AD DS means re-provisioning them as Microsoft Entra joined; this count is the size of that job.
- **Note**: Covers only clients that report a co-management state. NOT VERIFIED: data source is not documented.
- **Microsoft source**: https://learn.microsoft.com/intune/solutions/cloud-native-endpoints/entra-join-types

## SCT.CLOUD.001 Cloud management gateway in use

`Test-SctCloudManagementGateway` | Area: Cloud attach | Priority: High | Data source: Undocumented | Verified on a live site: No

Reports whether the site has cloud management gateway connection points.

- **Reads**: SMS_SystemResourceList where RoleName is "SMS Cloud Proxy Connector".
- **Decides**: always Info, with the server names.
- **Why**: internet-only clients talk to the site through the gateway, and the gateway is an Azure resource that has to be deleted from the console, not left behind.
- **Note**: Shows that a gateway is set up, not whether it is healthy. NOT VERIFIED: the role name string.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/manage/cmg/modify-cloud-management-gateway#delete-the-service

## SCT.CLIENT.001 Automatic client push is off

`Test-SctClientPush` | Area: Client deployment | Priority: High | Data source: Undocumented | Verified on a live site: Yes, on 2603

Reports whether automatic site-wide client push is on and whether it may fall back to NTLM.

- **Reads**: SMS_SCI_SCProperty for item type SMS_DISCOVERY_DATA_MANAGER: property SETTINGS (Value1 = Active means automatic push is on) and ENABLEKERBEROSCHECK (Value 3 = NTLM fallback allowed; 2 = not allowed; any other value = unknown).
- **Decides**: Warning when automatic push is on, or when NTLM fallback is allowed. Pass otherwise. Investigate when the setting is not found.
- **Why**: automatic push reinstalls clients you remove during a cutover, and push with NTLM fallback is a known way to capture and relay the push account's credentials.
- **Note**: VERIFIED on 2603: Active and the value 2 were compared with the console (automatic push ticked, NTLM fallback not ticked) and matched. Until 0.12.0 the check read the value the wrong way round and reported fallback as allowed on that site. The value 3 (fallback allowed) was not seen on a live site; it is taken from what community tools read. Neither property is documented by Microsoft.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation

## SCT.CLIENT.003 Client push installation accounts

`Test-SctClientPushAccount` | Area: Client deployment | Priority: High | Data source: Undocumented | Verified on a live site: Yes, on 2603

Lists the client push installation accounts configured at the site.

- **Reads**: SMS_SCI_SCPropertyList where PropertyListName is "Reserved2" (the list of push account names).
- **Decides**: Pass when there are none. Warning when there are any, with the names in Data.
- **Why**: push accounts are local administrators on clients. They are a known attack path and must be removed when the site is decommissioned.
- **Note**: NOT VERIFIED: "Reserved2" is what community tools read; Microsoft does not document it.
- **Note**: Data holds account names. Keep results out of public places.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#client-push-installation

## SCT.ACCT.001 Network access accounts

`Test-SctNetworkAccessAccount` | Area: Accounts | Priority: High | Data source: Undocumented | Verified on a live site: No

Reports whether network access accounts are configured at the site.

- **Reads**: SMS_SCI_ClientComp for client component "Software Distribution", property list "Network Access User Names".
- **Decides**: Pass when there are none. Warning when there are any, with the names in Data. Investigate when the component is not found.
- **Why**: the network access account's password is sent to every client and can be recovered there. With Enhanced HTTP or PKI it is usually not needed at all.
- **Note**: NOT VERIFIED: the component and list names are not documented by Microsoft.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts#network-access-account

## SCT.DISC.001 Discovery methods that are enabled

`Test-SctDiscoveryMethod` | Area: Discovery | Priority: High | Data source: Undocumented | Verified on a live site: No

Lists which Active Directory and network discovery methods are enabled.

- **Reads**: SMS_SCI_Component rows whose name contains DISCOVERY; for System, User, Group and Forest discovery, property SETTINGS (Value1 = ACTIVE means enabled); for Network Discovery, property "Discovery Enabled" (Value1 = TRUE means enabled). Heartbeat Discovery is read from SMS_SCI_ClientConfig, item "Client Properties", property "Enable Heartbeat DDR" (Value = 1 means enabled).
- **Decides**: Warning when Heartbeat Discovery is found and off (clients then drop to inactive and their records age out). Otherwise Info, listing the enabled methods. Investigate when no discovery component is found. (Maintainer's decision, 2026-12-07.)
- **Why**: discovery keeps creating device records from Active Directory. It has to be off before decommission and it shows how much the site still depends on AD DS.
- **Note**: NOT VERIFIED against the console. All setting names and values were seen on a live 2603 site (0.12.0); before that, Network Discovery was read from the wrong property and Heartbeat Discovery was not covered. Heartbeat Discovery is how clients report that they are alive; it is expected to be on while clients exist.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/run-discovery

## SCT.CLIENT.002 Inactive clients are within the limit

`Test-SctInactiveClient` | Area: Client health | Priority: Medium | Data source: Documented | Verified on a live site: No

Reports the share of clients in All Systems that the site counts as inactive.

- **Reads**: SMS_CH_SummaryCurrent for one collection (ClientsTotal, ClientsInactive).
- **Decides**: Warning when the inactive share is above -MaxInactivePercent. Pass otherwise. Info when the site has no clients. Investigate when no summary row exists.
- **Why**: inactive clients are devices nobody is managing; in a migration they are the ones that get left behind.
- **Settings you can change**: `-MaxInactivePercent`: Limit in percent. Default 10: this toolkit's convention, not a Microsoft limit. `-CollectionId`: Collection to read. Default SMS00001 (All Systems).
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/core/clients/status/sms_ch_summarycurrent-server-wmi-class

## SCT.CLIENT.006 Servers and workstations among clients

`Test-SctClientOperatingSystem` | Area: Client deployment | Priority: High | Data source: Documented | Verified on a live site: No

Counts clients by server and workstation operating systems.

- **Reads**: SMS_R_System where Client = 1 (OperatingSystemNameandVersion).
- **Decides**: always Info. Counts records whose operating system text contains "Server" or "Workstation"; the rest are "other".
- **Why**: Intune does not manage Windows Server in production, so servers need their own plan before a site is removed.
- **Note**: NOT VERIFIED: that the text always contains "Server" or "Workstation". A large "other" count means the match needs work.
- **Note**: Reads one row per client, so it is the slowest check on a large site.
- **Microsoft source**: https://learn.microsoft.com/azure/azure-arc/servers/modernize-server-management

## SCT.SUP.001 Software update points in use

`Test-SctSoftwareUpdatePoint` | Area: Software updates | Priority: High | Data source: Documented | Verified on a live site: No

Reports whether the site has software update points.

- **Reads**: SMS_SystemResourceList where RoleName is "SMS Software Update Point".
- **Decides**: always Info, with the server names.
- **Why**: clients that scan against WSUS keep pointing at it after the site is gone unless their scan source settings are cleaned up first.
- **Note**: NOT VERIFIED: the exact role name string.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/sum/deploy-use/integrate-windows-update-client-policies

## SCT.REPL.001 Applications to replace

`Test-SctApplication` | Area: Content to replace | Priority: High | Data source: Documented | Verified on a live site: No

Counts applications, and how many are deployed, retired or superseded.

- **Reads**: SMS_Application where IsLatest = 1 (IsDeployed, IsExpired, IsSuperseded, NumberOfDeploymentTypes).
- **Decides**: always Info, with the counts.
- **Why**: every deployed application has to be rebuilt in Intune (usually as a Win32 app). The deployed count is the size of that job; retired and superseded ones usually do not need to move.
- **Microsoft source**: https://learn.microsoft.com/intune/app-management/deployment/win32

## SCT.REPL.003 Task sequences to replace

`Test-SctTaskSequence` | Area: Content to replace | Priority: High | Data source: Documented | Verified on a live site: No

Counts task sequences, and how many deploy an operating system.

- **Reads**: SMS_TaskSequencePackage (BootImageID).
- **Decides**: always Info. A task sequence with a boot image is counted as operating system deployment.
- **Why**: task sequences have no direct Intune equivalent; operating system deployment moves to Windows Autopilot and the others to apps or scripts.
- **Microsoft source**: https://learn.microsoft.com/autopilot/tutorial/autopilot-scenarios

## SCT.OPS.001 Site components are healthy

`Test-SctComponentStatus` | Area: Site operations | Priority: Medium | Data source: Documented | Verified on a live site: Yes, on 2603

Reports site components that are in a warning or critical state since midnight.

- **Reads**: SMS_ComponentSummarizer (ComponentName, Status) for one tally interval.
- **Decides**: Fail when any component is critical, Warning when any is in warning, Pass when all are OK, Investigate when nothing is returned. This is the same view as Monitoring > Component Status in the console.
- **Why**: do not start a migration on a site that is already unhealthy; fix or note it first.
- **Settings you can change**: `-TallyInterval`: Period to summarize. Default 0001128000100008 = since 12:00 AM. The class needs an interval in every query.
- **Note**: NOT VERIFIED: the tally interval value.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/manage/sms_componentsummarizer-server-wmi-class

## SCT.OPS.002 Site system roles are healthy

`Test-SctSiteSystemStatus` | Area: Site operations | Priority: Medium | Data source: Documented | Verified on a live site: No

Reports site system roles that are in a warning or critical state.

- **Reads**: SMS_SiteSystemSummarizer (Role, SiteSystem, Status).
- **Decides**: as Test-SctComponentStatus. Same view as Monitoring > Site System Status in the console.
- **Why**: shows servers that are down or out of disk space before you rely on them for a migration.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system

## SCT.OPS.003 Software update synchronization succeeds

`Test-SctUpdateSync` | Area: Software updates | Priority: Medium | Data source: Documented | Verified on a live site: No

Reports whether the last software update synchronization succeeded.

- **Reads**: SMS_SUPSyncStatus (LastSyncState). Microsoft documents 6703 = failed and 6707 = out of sync with the upstream server.
- **Decides**: Fail on any failed server, Warning on any out-of-sync server, Pass otherwise, Info when the site has no synchronization status (no software update point).
- **Why**: if updates are not synchronizing, devices may already be behind before update management moves to Intune.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/sum/sms_supsyncstatus-server-wmi-class

## SCT.OPS.004 Boundaries belong to a boundary group

`Test-SctBoundaryWithoutGroup` | Area: Site operations | Priority: Low | Data source: Documented | Verified on a live site: No

Reports boundaries that are not a member of any boundary group.

- **Reads**: SMS_Boundary (GroupCount).
- **Decides**: Warning when any boundary has GroupCount 0. Pass otherwise.
- **Why**: clients in a boundary with no group find no management point or content, which shows up as "unhealthy clients" that are really a site configuration gap.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/boundary-groups

## SCT.SEC.001 PXE distribution points have a password

`Test-SctPxePassword` | Area: Security | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports distribution points that answer PXE requests without a password.

- **Reads**: SMS_SCI_SysResUse for role "SMS Distribution Point"; properties IsPXE (1 = PXE on), PXEPassword (Value1 filled = a password is set) and SupportUnknownMachines (1 = answers unknown computers).
- **Decides**: Pass when no distribution point has PXE on, or all PXE ones have a password. Warning when any has none.
- **Why**: without a PXE password anyone on the network can start a deployment and read what the task sequence carries, including accounts. Idea from Misconfiguration Manager (PXE credential theft); no code copied.
- **Note**: NOT VERIFIED: the property names. The check cannot judge how strong a password is.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/osd/deploy-use/use-pxe-to-deploy-windows-over-the-network

## SCT.SEC.002 Boot images have command support off

`Test-SctBootImageCommandSupport` | Area: Security | Priority: Medium | Data source: Documented | Verified on a live site: No

Reports boot images that have command support (the F8 command prompt) enabled.

- **Reads**: SMS_BootImagePackage (EnableLabShell).
- **Decides**: Warning when any boot image has it on. Pass otherwise.
- **Why**: command support gives anyone at the keyboard a system command prompt during deployment. Useful in a lab, a risk in production.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images

## SCT.SEC.003 Administrative users

`Test-SctAdministrator` | Area: Security | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts administrative users and, where the role names are returned, Full Administrators.

- **Reads**: SMS_Admin (LogonName, IsGroup, RoleNames).
- **Decides**: Warning when Full Administrators exceed -MaxFullAdministrators. Pass otherwise. Info when the role names come back empty (they may be a lazy property), with the plain count. Investigate when no administrator is returned.
- **Why**: a Full Administrator controls every managed device. Fewer is safer, and the list is what has to be reviewed before and after a migration.
- **Settings you can change**: `-MaxFullAdministrators`: Limit. Default 5: this toolkit's convention, not a Microsoft limit.
- **Note**: NOT VERIFIED: whether RoleNames is returned by a query. Names are counted, not returned in Data.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/understand/fundamentals-of-role-based-administration

## SCT.SEC.004 Forests managed by the hierarchy

`Test-SctForest` | Area: Security | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Counts the Active Directory forests the hierarchy knows about.

- **Reads**: SMS_ADForest (ForestFQDN).
- **Decides**: always Info, with the forest names.
- **Why**: one hierarchy that manages several forests or security tiers links their security: whoever controls the site controls devices in all of them. Idea from Misconfiguration Manager; no code copied.
- **Note**: NOT VERIFIED: class and property name.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/communications-between-endpoints

## SCT.BG.001 Boundary groups have boundaries and site systems

`Test-SctBoundaryGroup` | Area: Site operations | Priority: Low | Data source: Documented | Verified on a live site: No

Reports boundary groups that have no boundaries or no site systems.

- **Reads**: SMS_BoundaryGroup (Name, MemberCount, SiteSystemCount).
- **Decides**: Warning when any boundary group has no boundaries or no site systems. Pass otherwise. Info when the site has no boundary groups.
- **Why**: a boundary group with no site systems gives its clients nowhere to get content or policy from, and one with no boundaries does nothing. Both are leftovers worth cleaning up before the boundaries are used to plan a migration by location.
- **Note**: Group names are not returned in Data, only counts.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_boundarygroup-server-wmi-class

## SCT.COLL.001 Incrementally updated collections are within the limit

`Test-SctIncrementalCollection` | Area: Site operations | Priority: Low | Data source: Documented | Verified on a live site: No

Counts collections that use incremental updates and compares the count with Microsoft's guidance.

- **Reads**: SMS_Collection (RefreshType). Microsoft documents the values 1 = manual, 2 = periodic, 4 = constant (incremental) update; 6 is periodic and incremental together.
- **Decides**: Fail when more than -FailIncremental collections update incrementally. Warning when more than -MaxIncremental do. Pass otherwise. Info when no refresh type is returned (see the note).
- **Why**: Microsoft's best-practice page says to keep incrementally updated collections to about 200, because more can delay collection evaluation. Slow evaluation makes pilot and migration collections lag behind reality.
- **Settings you can change**: `-MaxIncremental` (default 125, warning) and `-FailIncremental` (default 200, the number in Microsoft's best-practice guidance).
- **Note**: NOT VERIFIED: Microsoft marks RefreshType as a lazy property, so a query may return it empty. The check then reports Info instead of a wrong count.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/best-practices-for-collections#limit-incremental-updates

## SCT.COLL.002 Collections that carry variables

`Test-SctCollectionVariable` | Area: Security | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts collections that have collection variables defined.

- **Reads**: SMS_Collection (CollectionVariablesCount). Only the count per collection is read; variable names and values are not.
- **Decides**: Warning when any collection has variables, with the number of collections and variables. Pass when none has.
- **Why**: collection variables are handed to task sequences and often hold passwords or keys. Misconfiguration Manager lists them as a place credentials are recovered from. They need reviewing, and removing when the site is decommissioned. Idea from Misconfiguration Manager; no code copied.
- **Note**: The check cannot tell whether a variable holds a secret. It only tells you where to look: the collection properties, Collection Variables tab.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/core/clients/collections/sms_collection-server-wmi-class

## SCT.SUP.002 Automatic deployment rules

`Test-SctAutoDeploymentRule` | Area: Software updates | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts automatic deployment rules and reports enabled rules whose last run failed.

- **Reads**: SMS_AutoDeployment (AutoDeploymentEnabled, LastErrorCode, IsServicingPlan).
- **Decides**: Warning when an enabled rule has a last error code other than 0. Info otherwise, with the counts. Info when there are no rules.
- **Why**: automatic deployment rules are how the site patches devices. Each enabled rule is something Intune update rings or Windows Autopatch has to take over, and a failing rule means devices may already be behind.
- **Note**: A last error code stays until the next successful run; a rule that failed once long ago and has not run since still counts.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/sum/sms_autodeployment-server-wmi-class

## SCT.REPL.010 Packages to replace

`Test-SctPackage` | Area: Content to replace | Priority: High | Data source: Documented | Verified on a live site: No

Counts classic software distribution packages.

- **Reads**: SMS_Package where PackageType = 0 (regular software distribution packages; other types are drivers, images and so on).
- **Decides**: always Info, with the count.
- **Why**: classic packages and programs have no Intune equivalent. Each one still in use has to become a Win32 app or a script. This count sits beside the application count as the size of the repackaging job.
- **Note**: NOT VERIFIED: that PackageType 0 excludes everything except classic packages. Whether a package is still deployed is not checked here.
- **Microsoft source**: https://learn.microsoft.com/intune/app-management/deployment/win32

## SCT.REPL.012 Deployments by type

`Test-SctDeployment` | Area: Content to replace | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts the deployments the site is running, by type.

- **Reads**: SMS_DeploymentSummary (FeatureType). Types counted: 1 application, 2 program (classic package), 5 software update, 6 configuration baseline, 7 task sequence; anything else is "other".
- **Decides**: always Info, with the count per type.
- **Why**: a deployment is something the site is actively doing to devices. The counts show what is really in use, as opposed to what merely exists, and so what stops when the client is removed.
- **Note**: NOT VERIFIED: the meaning of each FeatureType number, which is from general product knowledge.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/manage/use-alerts-and-the-status-system

## SCT.OPS.005 Content is distributed without errors

`Test-SctContentDistribution` | Area: Site operations | Priority: Medium | Data source: Documented | Verified on a live site: No

Reports distribution point groups that have content in an error state.

- **Reads**: SMS_DPGroupInfo (NumberErrors, NumberInProgress, NumberSuccess) for each distribution point group.
- **Decides**: Warning when any group reports errors. Pass otherwise. Info when the site has no distribution point groups (content sent to single distribution points is not covered).
- **Why**: content that failed to reach its distribution points means installs fail in those locations, which shows up during a migration as "the app works here but not there".
- **Note**: NOT VERIFIED: that these counters match Monitoring > Distribution Status > Distribution Point Group Status in the console.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_dpgroupinfo-server-wmi-class

## SCT.SRV.001 Site server disks have free space

`Test-SctSiteServerDisk` | Area: Site server | Priority: Medium | Data source: Documented | Requires: ServerWmi | Verified on a live site: No

Reports fixed disks on the site server that are low on free space.

- **Reads**: Win32_LogicalDisk where DriveType = 3 (fixed disks) in root\cimv2 on the site server.
- **Decides**: Fail when any disk has less than -FailPercent free. Warning when any has less than -WarnPercent free. Pass otherwise. Investigate when Windows on the server cannot be read.
- **Why**: a full disk stops the site: inboxes back up, content cannot be distributed, the database stops growing. Every community health tool looked at checks this first.
- **Settings you can change**: `-WarnPercent` (default 20) and `-FailPercent` (default 10). Both are this toolkit's defaults, not Microsoft limits.
- **Note**: Covers only the server named in -SiteServer, not every site system.
- **Microsoft source**: https://learn.microsoft.com/windows/win32/cimwin32prov/win32-logicaldisk

## SCT.SRV.002 Local administrators of the site server

`Test-SctSiteServerAdministrator` | Area: Site server | Priority: Medium | Data source: Documented | Requires: ServerWmi | Verified on a live site: No

Lists the members of the local Administrators group on the site server.

- **Reads**: Win32_Group with SID S-1-5-32-544 (the built-in Administrators group, whatever its name is in the server's language), then Win32_GroupUser for its members, in root\cimv2 on the site server.
- **Decides**: always Info, with the number of members and their names in Data. Investigate when Windows on the server cannot be read.
- **Why**: a local administrator of the site server can take over the whole hierarchy and every device it manages. Misconfiguration Manager treats the site server as a top-tier asset for that reason. Idea from Misconfiguration Manager; no code copied.
- **Note**: Members of nested groups are not expanded. Data holds account names; keep results out of public places.
- **Microsoft source**: https://learn.microsoft.com/windows/win32/cimwin32prov/win32-groupuser

## SCT.CLOUD.004 Client communication uses HTTPS or Enhanced HTTP

`Test-SctClientCommunication` | Area: Cloud attach | Priority: High | Data source: Undocumented | Verified on a live site: Yes, on 2603

Reports how clients are allowed to talk to the site: HTTPS only, Enhanced HTTP, or plain HTTP.

- **Reads**: SMS_SCI_Component, component SMS_SITE_COMPONENT_MANAGER, property IISSSLState (a number made of flags), and SMS_SCI_SysResUse rows for management points and distribution points, property SslState. The flags are read as: 1024 = Enhanced HTTP (the site makes its own certificates for HTTP site systems); 64 or 128 = HTTP connections are allowed; 32 = clients check the certificate revocation list; 256 = clients use a PKI certificate when they have one. No HTTP flag and no 1024 = HTTPS only.
- **Decides**: Fail when HTTP is allowed and Enhanced HTTP is off (plain HTTP). Pass for HTTPS only or Enhanced HTTP. Investigate when the component or the property is missing. (Maintainer's decision, 2026-12-07.)
- **Why**: Microsoft has deprecated plain HTTP client communication. A site on HTTP without Enhanced HTTP should be moved before any other project work, and cloud management gateway and co-management features depend on HTTPS or Enhanced HTTP.
- **Note**: VERIFIED on 2603 for one value: 1248 was compared with the console (HTTPS or EHTTP, revocation list check on, PKI client certificate off) and matched. The meaning of each flag is not documented by Microsoft and is worked out from the values that sites show, so other values (HTTPS only, plain HTTP on older versions) are still unproven. The 2603 console no longer offers plain HTTP at all. The Fail state (plain HTTP) has not been seen on a live site; the 2603 console no longer offers it.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/enhanced-http

## SCT.CLIENT.004 Software update-based client installation is off

`Test-SctUpdateBasedClientInstall` | Area: Client deployment | Priority: High | Data source: Undocumented | Verified on a live site: Yes, on 2603

Reports whether the site publishes the client to WSUS (software update-based client installation).

- **Reads**: SMS_SCI_Component, component SMS_WSUS_CONFIGURATION_MANAGER, property SMSClientDeployment (Value1 = Disabled when off).
- **Decides**: Warning when it is on. Pass when it is off. Investigate when the component or the property is missing. (Maintainer's decision, 2026-12-07.)
- **Why**: with this on, every domain computer that scans against the software update point installs or reinstalls the client by itself. It has to be off before clients are removed, or removed clients come back.
- **Note**: VERIFIED on 2603 for the off state: the value Disabled was compared with the console (box unticked) and matched. The value it has when on was not seen, so anything other than Disabled is reported as on.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/deploy-clients-to-windows-computers#BKMK_DeployClientSUP

## SCT.ACCT.002 Active Directory discovery accounts

`Test-SctDiscoveryAccount` | Area: Accounts | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Lists the accounts that Active Directory discovery methods run as.

- **Reads**: SMS_SCI_Component rows whose name contains DISCOVERY; their property lists whose name starts with "AD Accounts:" (one list per search location; the values are the accounts).
- **Decides**: Warning when any named account is used, listing the accounts. Pass when there is none (discovery then runs as the site server's computer account). (Maintainer's decision, 2026-12-07; the same treatment as the network access account.)
- **Why**: each of these is an Active Directory account the site depends on. They are part of what has to be found and retired when the site is decommissioned, and they are often over-privileged.
- **Note**: NOT VERIFIED against the console. The list name was seen on a live 2603 site. The result holds account names: keep saved results out of public places.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/accounts

## SCT.SUP.003 Software update points use SSL to WSUS

`Test-SctUpdatePointConnection` | Area: Software updates | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports how each software update point connects to WSUS: ports, SSL, and the WSUS database.

- **Reads**: SMS_SCI_SysResUse rows with RoleName "SMS Software Update Point"; properties SSLWSUS (1 = WSUS requires SSL), WSUSIISPort, WSUSIISSSLPort, UseProxy, and DBServerName (Value2; a name that ends in MICROSOFT##WID means the Windows Internal Database).
- **Decides**: Warning when any software update point does not use SSL to WSUS. Pass when all do. Info with a count of 0 when there is none. (Maintainer's decision, 2026-12-07.)
- **Why**: WSUS without SSL lets a device on the network tamper with update metadata; it is a known attack path against Configuration Manager. The database type matters for WSUS maintenance while the site still runs.
- **Note**: NOT VERIFIED against the console. Property names and values were seen on a live 2603 site with SSL off. The database type is reported as a fact and is not judged.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/sum/get-started/software-update-point-ssl

## SCT.JOIN.002 Cloud services in the default client settings

`Test-SctCloudClientSetting` | Area: Identity | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports the cloud settings in the default client settings: Entra registration, cloud gateway, cloud content.

- **Reads**: SMS_SCI_ClientComp, client component "Cloud"; properties AutoAADJoin (automatically register new domain-joined Windows devices with Microsoft Entra ID), AllowCMG (clients may use a cloud management gateway), AllowCloudDP (clients may use cloud distribution points), AutoMDMEnrollment.
- **Decides**: always Info. Investigate when the component is missing.
- **Why**: Entra registration by the client is one of the ways devices become hybrid joined, which co-management needs. These are the defaults only: custom client settings deployed to collections can override them and are not read by this check.
- **Note**: NOT VERIFIED against the console. Property names were seen on a live 2603 site; which console tick box each one stands for is taken from its name. Custom client settings are not covered.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings#cloud-services

## SCT.SITE.003 Site maintenance tasks

`Test-SctMaintenanceTask` | Area: Site | Priority: Low | Data source: Documented | Verified on a live site: No

Lists the site maintenance tasks and which of them are off.

- **Reads**: SMS_SCI_SQLTask for the site: TaskName, Enabled, DeleteOlderThan, DaysOfWeek.
- **Decides**: always Info, with the number of tasks that are on and the names of those that are off. Investigate when no task is returned.
- **Why**: the clean-up tasks decide how many stale device records the site keeps. Tasks that are off (for example the ones that delete inactive or obsolete client records) explain inflated client counts, which matter when the same devices are counted for a migration.
- **Note**: NOT VERIFIED against the console. A live 2603 site returned 48 tasks. The backup task has its own check, SCT.SITE.002. Which tasks should be on is an open decision for the maintainer; several are off by default.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/manage/reference-for-maintenance-tasks

## SCT.CLIENT.005 Site and client install properties published to AD DS

`Test-SctActiveDirectoryPublishing` | Area: Client deployment | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports whether the site publishes itself to Active Directory, and the client install properties it publishes.

- **Reads**: SMS_SCI_SiteDefinition for the site, property list "Forest Publishing List" (the forests the site publishes to); and SMS_SCI_Component, component SMS_CLIENT_CONFIG_MANAGER, property "Advanced Client Command Line" (Value1: the client install properties).
- **Decides**: always Info. Investigate when the site definition is not returned.
- **Why**: a site published to Active Directory is found by any client setup that runs without properties, which then assigns the device to the site again. The published records (System Management container) are also something to remove from AD DS when the site is retired.
- **Note**: NOT VERIFIED against the console. Both names were seen on a live 2603 site that publishes to one forest. The result holds forest names: keep saved results out of public places.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-installation-properties-published-to-active-directory-domain-services

## SCT.CLIENT.007 Client versions in use

`Test-SctClientVersion` | Area: Client deployment | Priority: Low | Data source: Documented | Verified on a live site: No

Counts clients by client version.

- **Reads**: SMS_R_System where Client = 1: ClientVersion.
- **Decides**: always Info, with a count per version, most common first.
- **Why**: shows how current the installed clients are before they are removed or co-managed. Many versions, or versions far behind the site, usually mean client upgrades are not reaching devices.
- **Note**: NOT VERIFIED against the console. The property was seen on a live 2603 site. Reads one row per client, so it takes longer on a large site. No judgement is made on which versions are too old.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/manage/upgrade/upgrade-clients-for-windows-computers

## SCT.INV.001 Sites in the hierarchy

`Test-SctHierarchy` | Area: Site inventory | Priority: Medium | Data source: Documented | Verified on a live site: No

Lists the sites in the hierarchy: central administration site, primary sites and secondary sites.

- **Reads**: SMS_Site: SiteCode, SiteName, Type (1 = secondary, 2 = primary, 4 = central administration site), ReportingSiteCode, Version, ServerName.
- **Decides**: always Info. Investigate when no site is returned.
- **Why**: the hierarchy sets the removal order (secondary sites first, then primary sites, then the central administration site) and how many servers the project covers.
- **Note**: NOT VERIFIED against the console. Seen on a live 2603 site with one primary site only; a hierarchy with a central administration site or secondary sites has not been read. The result holds server names.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/deploy/install/uninstall-sites-and-hierarchies

## SCT.INV.002 Site systems and their roles

`Test-SctSiteSystemRole` | Area: Site inventory | Priority: Medium | Data source: Documented | Verified on a live site: No

Lists every site system server and the roles it holds.

- **Reads**: SMS_SystemResourceList: ServerName, RoleName, SiteCode.
- **Decides**: always Info, one entry per server with its roles. Investigate when nothing is returned.
- **Why**: this is the list of servers and roles to remove at decommission, and it shows which features are in use (reporting, state migration, endpoint protection, cloud connection points).
- **Note**: NOT VERIFIED against the console. A live 2603 site returned ten roles on one server. Role names are shown as the site stores them ("SMS Management Point"), which is not always the console's wording. The result holds server names: keep saved results out of public places.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/deploy/install/uninstall-sites-and-hierarchies

## SCT.INV.005 SMS Providers and site database server

`Test-SctProviderAndDatabase` | Area: Site inventory | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Lists the SMS Provider servers and the site database server.

- **Reads**: SMS_SystemResourceList rows with RoleName "SMS Provider" and "SMS SQL Server" (the servers); and SMS_SCI_SysResUse for "SMS SQL Server": property list "Databases" (the database name) and properties "SQL Server Service Logon Account" and "SQL Server Agent Service Logon Account" (Value2).
- **Decides**: always Info. Investigate when neither role is returned.
- **Why**: these are the servers this toolkit connects to and the ones to clean up last. The SQL Server service accounts are accounts the site depends on, to find and retire with it.
- **Note**: NOT VERIFIED against the console. All names were seen on a live 2603 site. On that site the database list came back as one comma-separated value, which 0.12.0 did not read (the database name stayed empty); fixed in 0.12.1. The result holds server and account names: keep saved results out of public places.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/plan-design/hierarchy/plan-for-the-sms-provider

## SCT.REPL.007 Collections and maintenance windows

`Test-SctCollection` | Area: Content to replace | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts collections by kind and how many carry maintenance windows.

- **Reads**: SMS_Collection: CollectionID, CollectionType (1 = user, 2 = device), IsBuiltIn, ServiceWindowsCount, MemberCount.
- **Decides**: always Info. Investigate when no collection is returned.
- **Why**: collections that target deployments become Microsoft Entra groups, and maintenance windows have no one-to-one equivalent in Intune, so each needs a decision. Built-in collections are counted apart because they are not work.
- **Note**: NOT VERIFIED against the console. All five properties were returned by a query on a live 2603 site that has only the ten built-in collections. Query rules are not read (the rules are a lazy property and would need one read per collection).
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/use-maintenance-windows

## SCT.REPL.008 Custom client settings

`Test-SctClientSetting` | Area: Content to replace | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts the custom client settings and how many are deployed.

- **Reads**: SMS_ClientSettings: Name, Type (1 = device, 2 = user), Priority, Enabled, AssignmentCount. The default client settings are not a row of this class.
- **Decides**: always Info, with a count of 0 when there are none.
- **Why**: every custom client setting is a decision someone made for a group of devices. Each one needs an owner in Intune or a decision to drop it.
- **Note**: NOT VERIFIED. The class and property names were read from a live 2603 site, but that site has no custom client settings, so no row has been seen. What each setting contains is not read.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings

## SCT.REPL.004 Configuration baselines to replace

`Test-SctConfigurationBaseline` | Area: Content to replace | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts configuration baselines and how many are deployed.

- **Reads**: SMS_ConfigurationBaselineInfo: LocalizedDisplayName, IsAssigned, IsEnabled, AssignedCount.
- **Decides**: always Info, with a count of 0 when there are none.
- **Why**: baselines that are deployed keep checking, and some keep changing, settings on devices. Each needs an Intune compliance policy, configuration profile or remediation, or a decision to drop it.
- **Note**: NOT VERIFIED. The class and property names were read from a live 2603 site, but that site has no baseline, so no row has been seen. Whether a deployment remediates is on the deployment, not on the baseline, and is not read yet.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/compliance/deploy-use/create-configuration-baselines

## SCT.REPL.011 Boot images, operating system images and driver packages

`Test-SctOsDeploymentContent` | Area: Content to replace | Priority: Low | Data source: Documented | Verified on a live site: No

Counts boot images, operating system images and driver packages.

- **Reads**: SMS_BootImagePackage, SMS_ImagePackage, SMS_OperatingSystemInstallPackage and SMS_DriverPackage (whole objects: naming properties fails on SMS_BootImagePackage).
- **Decides**: always Info with the four counts. The two boot images Configuration Manager creates at setup are shown apart.
- **Why**: none of these carry over. They go away with operating system deployment and are listed so the size of what is being retired is on record.
- **Note**: NOT VERIFIED against the console. Boot images were read on a live 2603 site (two, both created at setup); that site has no operating system image, upgrade package or driver package, so those three reads returned no row there. A setup boot image is recognised by DefaultImage being true.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/osd/get-started/manage-boot-images

## SCT.CLOUD.003 Microsoft Entra tenants and app registrations connected to the site

`Test-SctEntraConnection` | Area: Cloud attach | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Counts the Microsoft Entra tenants, app registrations and cloud services connected to the site.

- **Reads**: SMS_AAD_Tenant_Ex (ID), SMS_AAD_Application_Ex (ID, IsClientApp, SecretKeyExpiry) and SMS_Azure_CloudService (ID, ServiceType). No tenant Id, application Id or secret is read.
- **Decides**: always Info with the three counts and the number of app registrations whose secret has expired.
- **Why**: app registrations and their secrets stay behind in the tenant after the site is gone, and tenant connections have to be removed in order. An expired secret also means a cloud feature has already stopped.
- **Note**: NOT VERIFIED. The class and property names were read from a live 2603 site with no tenant connected, so no row has been seen; it needs a site with a tenant. What the ServiceType numbers stand for is not known.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/deploy/configure/azure-services-wizard

## SCT.INV.003 Distribution points and PXE

`Test-SctDistributionPoint` | Area: Site inventory | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts distribution points and how many are PXE-enabled, pull or internet-facing.

- **Reads**: SMS_DistributionPointInfo (whole objects): ServerName, IsPXE, SupportUnknownMachines, IsPullDP, IsPeerDP, InternetFacing. The PXE password that the class also carries is never put in the result.
- **Decides**: always Info. A count of 0 when the site has no distribution point.
- **Why**: distribution points and PXE have no equivalent in Intune; every one is a server to retire and, where PXE is on, a build process to replace. PXE that answers unknown computers is also a security point (see SCT.SEC.001 for the password).
- **Note**: NOT VERIFIED. The class and its property names were read from a live 2603 site, but no row of it has been seen (the snapshot tool failed to count it). Content size is not read yet. The result holds server names.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/develop/reference/core/servers/configure/sms_distributionpointinfo-server-wmi-class

## SCT.REPL.006 Third-party software update catalogs

`Test-SctThirdPartyUpdateCatalog` | Area: Content to replace | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports whether third-party software update catalogs are in use.

- **Reads**: SMS_SCI_Component, component SMS_WSUS_SYNC_MANAGER, property EnableThirdPartyUpdates (1 = the site is set up for third-party updates); and SMS_ISVCatalogs (the number of catalogs known to the site, including the partner catalogs Configuration Manager lists by default).
- **Decides**: always Info.
- **Why**: third-party updates published through the site stop when the site goes. They need a replacement product, and devices that trusted the site's signing certificate keep that trust until it is removed.
- **Note**: NOT VERIFIED. The property was seen (value 0) on a live 2603 site; the catalog class exists there but its rows and properties have not been seen, so the check only counts rows and cannot yet tell a subscribed catalog from a listed one. A read of the catalog class that fails is reported in the summary, not as a failure.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/sum/deploy-use/third-party-software-updates

## SCT.REPL.013 Scripts in the Run Scripts library

`Test-SctRunScript` | Area: Content to replace | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts the scripts in the Run Scripts library and how many are approved.

- **Reads**: SMS_Scripts: ScriptName, ApprovalState, Author. Built-in rows (author "Microsoft", or the CMPivot script) are counted apart from the site's own.
- **Decides**: always Info. A count of 0 when the library holds no script of the site's own.
- **Why**: Run Scripts is how many teams do on-demand fixes. Each script people still rely on needs a new home in Intune (a platform script or a Remediation run on demand) before the site is retired.
- **Note**: NOT VERIFIED. The class name SMS_Scripts was confirmed on a live 2603 site (SMS_Script is not a class there); no row and no property of it has been seen. The approval numbers used (0 = waiting, 1 = declined, 3 = approved) and the way built-in rows are recognised are assumptions. The result holds script names.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/apps/deploy-use/create-deploy-scripts

## SCT.REPL.009 Endpoint Protection and antimalware policies

`Test-SctAntimalwarePolicy` | Area: Content to replace | Priority: Medium | Data source: Documented | Verified on a live site: No

Counts custom antimalware policies and reports whether the site has an Endpoint Protection point.

- **Reads**: SMS_AntimalwareSettings (custom policies): Name, Priority, AssignmentCount; and SMS_SystemResourceList for the role "SMS Endpoint Protection Point". The default antimalware policy is not a row of the first class.
- **Decides**: always Info.
- **Why**: antimalware policies have to exist as Intune endpoint security policies before the Endpoint Protection workload is moved, or devices fall back to defaults.
- **Note**: NOT VERIFIED. The class and property names were read from a live 2603 site that has no Endpoint Protection point and, as far as the snapshot shows, no custom policy, so no row has been seen. The role name is taken from the component list of that site.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/protect/deploy-use/endpoint-antimalware-policies

## SCT.SEC.005 Signing and encryption are required

`Test-SctSigningAndEncryption` | Area: Security | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports the site's signing and encryption settings and how new computers are approved.

- **Reads**: SMS_SCI_Component. From component SMS_SITE_COMPONENT_MANAGER: "Enforce Message Signing" (1 = clients must sign what they send), "Enforce Enhanced Hash Algorithm" (1 = SHA-256 required), "Auto Approval" (the client approval method). From component SMS_POLICY_PROVIDER: "Use Encryption" (1 = inventory and state messages are encrypted).
- **Decides**: Warning when signing, SHA-256 or encryption is found and off. Pass otherwise. The approval method is reported as a fact and not judged. Investigate when the site component manager is not returned. (Maintainer's decision, 2026-12-07. Encryption is off by default in the product, so expect this warning on most sites.)
- **Why**: these settings decide how well client traffic is protected while the site still runs, and they are standard items in a security review of a site that will stay in service through a long migration.
- **Note**: NOT VERIFIED against the console. The four property names and their values were seen on a live 2603 site (signing 1, SHA-256 1, encryption 0, approval 1). Which console option each approval number stands for (taken here as 0 = manual, 1 = computers in trusted domains, 2 = all computers) is an assumption until compared with Hierarchy Settings > Client Approval and Conflicting Records.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/plan-design/security/plan-for-security#signing-and-encryption

## SCT.SUP.004 Software updates in the default client settings

`Test-SctUpdateClientSetting` | Area: Software updates | Priority: Medium | Data source: Undocumented | Verified on a live site: No

Reports the software update switches in the default client settings.

- **Reads**: SMS_SCI_ClientComp, client component "Software Updates": Flags (not 0 = software updates enabled on clients), and properties WUfBEnabled, O365Management (the site manages Microsoft 365 Apps updates) and EnableThirdPartyUpdates.
- **Decides**: always Info. Investigate when the component is missing.
- **Why**: each switch that is on is something the site does for devices today and something Intune has to take over: update rings for Windows, an update channel policy for Microsoft 365 Apps, and a replacement for third-party updates. These are the defaults only; custom client settings can override them.
- **Note**: NOT VERIFIED against the console. The property names were seen on a live 2603 site with all three off and Flags = 1. That Flags 1 means "enabled" and 0 "disabled" is an assumption taken from the pattern across client components; the on value of each property has not been seen. Custom client settings are not read.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/clients/deploy/about-client-settings#software-updates

## SCT.INV.007 Reporting services point and custom reports

`Test-SctReportingPoint` | Area: Site inventory | Priority: Low | Data source: Documented | Verified on a live site: No

Reports whether the site has a reporting services point.

- **Reads**: SMS_SystemResourceList rows with RoleName "SMS SRS Reporting Point".
- **Decides**: always Info, naming the servers. A count of 0 when there is none.
- **Why**: reports that people wrote themselves live in SQL Server Reporting Services, are not part of the site backup, and do not carry over to Intune. Where a reporting point exists, someone has to list the custom reports and decide what replaces them.
- **Note**: NOT VERIFIED. The role name is taken from the component list of a live 2603 site that has no reporting point installed, so no row has been seen. The check cannot count custom reports: they are not in the SMS Provider. The result holds server names.
- **Microsoft source**: https://learn.microsoft.com/intune/configmgr/core/servers/manage/introduction-to-reporting
