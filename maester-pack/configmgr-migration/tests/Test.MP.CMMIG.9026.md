Counts collections that use incremental updates and compares the count with Microsoft's guidance.

This row shows site check `SCT.COLL.001` from a Configuration Manager assessment made with SccmToolkit. Maester did not read the site: the result was imported from the assessment's `results.json`, and the row says when that assessment ran.

- Priority in the toolkit, shown here as severity: **Low**.
- Data source: Documented by Microsoft.
- Not yet compared with the console on a live site.
- Where to look in the console: Assets and Compliance > Device Collections and User Collections > each collection > Properties > Membership Rules (Use incremental updates)

How the toolkit's words appear here: Pass is Passed; Fail and Warning are both Failed (the result text starts with the original word); Info is Passed with severity Info; Investigate stays Investigate; Skipped stays Skipped.

#### Remediation action

Turn off "Use incremental updates for this collection" on collections that do not need a member within minutes, starting with large ones and ones built on other incremental collections. Microsoft recommends keeping the total under about 200; above that, collection evaluation slows for the whole site: collection > Properties > Membership Rules. See [Microsoft's documentation](https://learn.microsoft.com/intune/configmgr/core/clients/manage/collections/best-practices-for-collections#limit-incremental-updates).

<!--- Results --->
%TestResult%