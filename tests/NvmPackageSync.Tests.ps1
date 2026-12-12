$modulePath = Join-Path $PSScriptRoot '..\src\NvmPackageSync\NvmPackageSync.psd1'
Import-Module $modulePath -Force

Describe 'モジュールの読み込み' {
    It 'Get-NvmRoot が公開される' {
        (Get-Command -Module NvmPackageSync).Name -contains 'Get-NvmRoot' | Should Be $true
    }
    It '内部関数は公開されない' {
        @(Get-Command -Module NvmPackageSync | Where-Object { $_.Name -like 'Invoke-*' }).Count | Should Be 0
    }
}

Describe 'Get-NvmRoot' {
    $saved = $env:NVM_HOME

    It 'NVM_HOME があれば nvm を呼ばずに返す（末尾の区切りは除去）' {
        InModuleScope NvmPackageSync {
            $env:NVM_HOME = 'C:\nvm\'
            Mock Invoke-NvmExe { throw '呼ばれてはならない' }
            Get-NvmRoot | Should Be 'C:\nvm'
            Assert-MockCalled Invoke-NvmExe -Times 0 -Exactly
        }
    }
    It 'NVM_HOME が無ければ "Current Root:" 形式の出力を解析する' {
        InModuleScope NvmPackageSync {
            $env:NVM_HOME = $null
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @('', 'Current Root: C:\Users\x\AppData\Roaming\nvm', '') } }
            Get-NvmRoot | Should Be 'C:\Users\x\AppData\Roaming\nvm'
        }
    }
    It 'パスだけの出力も解析できる' {
        InModuleScope NvmPackageSync {
            $env:NVM_HOME = $null
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @('D:\tools\nvm') } }
            Get-NvmRoot | Should Be 'D:\tools\nvm'
        }
    }
    It '解析できない出力ではエラー' {
        InModuleScope NvmPackageSync {
            $env:NVM_HOME = $null
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @('unexpected') } }
            { Get-NvmRoot } | Should Throw
        }
    }
    It 'nvm root が非0ならエラー' {
        InModuleScope NvmPackageSync {
            $env:NVM_HOME = $null
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 1; Output = @() } }
            { Get-NvmRoot } | Should Throw
        }
    }

    $env:NVM_HOME = $saved
}
