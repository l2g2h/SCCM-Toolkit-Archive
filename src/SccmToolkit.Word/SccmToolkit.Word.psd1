@{
    RootModule           = 'SccmToolkit.Word.psm1'
    ModuleVersion        = '0.3.0'
    GUID                 = '3c1b7b0e-51a4-4a0e-8f1d-6f2a9d7c4e55'
    Author               = 'SCCM-Toolkit contributors'
    Copyright            = '(c) SCCM-Toolkit contributors. MIT License. The Word writer is a vendored copy from l2g2h/maester-secure-score (MIT).'
    Description          = 'Writes the SCCM-Toolkit assessment as a Word document without Word installed.'
    PowerShellVersion    = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport    = @('Export-SctWordReport', 'Export-SctIntuneWordReport')
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
}
