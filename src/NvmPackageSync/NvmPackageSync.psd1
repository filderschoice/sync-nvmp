@{
    RootModule        = 'NvmPackageSync.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = '6f1d2c0e-3b7a-4c58-9a41-5e2f8d7b0c13'
    Author            = 'filderschoice'
    Copyright         = '(c) 2026 filderschoice'
    Description       = 'nvm-windows で Node.js のバージョンを切り替えた際に、グローバル npm パッケージを同期する。'
    PowerShellVersion = '5.1'
    FunctionsToExport = @('Get-NvmRoot', 'Get-NvmGlobalPackage', 'Sync-NvmPackage', 'Invoke-NvmSync')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @('nvmsync')
    PrivateData       = @{
        PSData = @{
            Tags       = @('nvm', 'nvm-windows', 'npm', 'node', 'Windows')
            LicenseUri = 'https://github.com/filderschoice/sync-nvmp/blob/main/LICENSE'
            ProjectUri = 'https://github.com/filderschoice/sync-nvmp'
        }
    }
}
