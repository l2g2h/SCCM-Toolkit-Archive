# Using the toolkit on a real engagement: a checklist

For the person running the toolkit at a customer. It says what is safe today, what is not proven, and what to
do before, during and after. Draft for the maintainer to change.

## What is safe to run today

| Piece | Changes anything? | Proven on |
|---|---|---|
| Site assessment (`Invoke-SccmAssessment.ps1`) | No. Read-only queries to the SMS Provider | One lab site (2603). Five checks confirmed against the console |
| Site snapshot (`tools/Export-SctSiteSnapshot.ps1`) | No. Use `-SkipRowCounts` on a production site | One lab site |
| Intune pack (`Invoke-CmMigrationPack.ps1`) | No. Read-only Graph calls | Not run against any tenant |
| Device checks (`Invoke-SctDeviceCheck` with no repair named) | Only writes its own results folder | Not run on a real device |
| Device repairs, client removal, client reinstall | YES | Not run on a real device. Pilot on test machines first |
| Reports (HTML, Word, site documentation, device report) | No | Built from made-up data |

## Before the engagement

- [ ] Written permission to run read-only assessment tooling on the site, and separate permission before any
      repair or removal step.
- [ ] An account with a read-only Configuration Manager role (Read-only Analyst). Local administrator on the site
      server only if the two site server checks are wanted.
- [ ] For the Intune pack: the Graph permissions listed in the pack's README, consented by the customer.
- [ ] Agree where results may be stored. They name servers, accounts, computers and the site code.
- [ ] Download the toolkit to a folder named for its version; note the version in your notes.

## During

- [ ] Run the site assessment. Keep the whole output folder.
- [ ] Use the console worksheet (`Export-SctVerificationSheet`) to confirm the findings you will put in front of
      the customer. Treat every unverified check as a lead, not as proof.
- [ ] Rows with "Investigate" mean the check could not read something: find out why before reporting.
- [ ] Device checks: a sample of devices first, by hand or through a report-only Intune package or Run Script.
- [ ] No repair, removal or reinstall without: the customer's go-ahead, `-WhatIf` first, a pilot group, and a way
      back (for removal: confirm automatic client push and software update-based installation are off, or the
      site will put the client back; for reinstall: the source path and install properties).

## After

- [ ] Remove the toolkit folder and `C:\ProgramData\SccmToolkit` from machines you ran it on.
- [ ] Remove any Intune package, Run Script or Group Policy you created for the checks, unless the customer keeps it.
- [ ] Store results only where agreed. Nothing from a customer goes into this repository, an issue, or a pull request.
- [ ] If a check was wrong, open an issue with the check Id, the versions, what the check said and what the
      console shows, with every name replaced.

## Known limits to tell the customer

- Most checks have not been confirmed against the console; the report says how many.
- The assessment reads the site's own data. It does not test whether devices can actually reach Intune.
- Counts are as of the run; a site changes daily.
