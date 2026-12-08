# Made-up Graph answers for the Intune pack's offline run

Every file here is invented (Contoso devices, no real tenant). `routes.json` says which file answers which Graph
address: the first entry whose `match` (a regular expression) fits the address wins; an address with no entry
gets an empty list. Used only by `tests/IntunePack.OfflineRun.ps1`.
