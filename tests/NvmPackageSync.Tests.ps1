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

Describe 'Get-NvmGlobalPackage' {
    function New-Pkg($dir, $json) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        if ($json) { Set-Content -LiteralPath (Join-Path $dir 'package.json') -Value $json -Encoding UTF8 }
    }

    $root = Join-Path $TestDrive 'nvm'
    $mods = Join-Path $root 'v18.0.0\node_modules'
    New-Pkg (Join-Path $mods 'npm') '{"name":"npm","version":"8.6.0"}'
    New-Pkg (Join-Path $mods 'typescript') '{"name":"typescript","version":"5.0.0"}'
    New-Pkg (Join-Path $mods '@angular\cli') '{"name":"@angular/cli","version":"17.1.2"}'
    New-Pkg (Join-Path $mods 'broken') $null
    New-Pkg (Join-Path $mods '.bin') $null
    New-Pkg (Join-Path $TestDrive 'linksrc') '{"name":"my-linked","version":"0.0.1"}'
    New-Item -ItemType Junction -Path (Join-Path $mods 'my-linked') -Value (Join-Path $TestDrive 'linksrc') | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $root 'v20.0.0') -Force | Out-Null

    $result = @(Get-NvmGlobalPackage -Version '18.0.0' -Root $root -WarningAction SilentlyContinue)

    It '通常パッケージを名前とバージョン付きで返す' {
        ($result | Where-Object Name -eq 'typescript').Version | Should Be '5.0.0'
        ($result | Where-Object Name -eq 'npm').Version | Should Be '8.6.0'
    }
    It 'スコープ付きパッケージを @scope/name で返す' {
        ($result | Where-Object Name -eq '@angular/cli').Version | Should Be '17.1.2'
    }
    It 'package.json 欠落と .bin は除く' {
        @($result | Where-Object { $_.Name -eq 'broken' -or $_.Name -eq '.bin' }).Count | Should Be 0
        $result.Count | Should Be 4
    }
    It 'package.json 欠落は警告する' {
        $w = Get-NvmGlobalPackage -Version '18.0.0' -Root $root 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }
        @($w).Count | Should Be 1
    }
    It 'リンクは IsLink = true、通常は false' {
        ($result | Where-Object Name -eq 'my-linked').IsLink | Should Be $true
        ($result | Where-Object Name -eq 'typescript').IsLink | Should Be $false
    }
    It '先頭に v を付けた指定も受け付ける' {
        @(Get-NvmGlobalPackage -Version 'v18.0.0' -Root $root -WarningAction SilentlyContinue).Count | Should Be 4
    }
    It 'node_modules が無いバージョンは空' {
        @(Get-NvmGlobalPackage -Version '20.0.0' -Root $root).Count | Should Be 0
    }
    It '存在しないバージョンはエラー' {
        { Get-NvmGlobalPackage -Version '99.0.0' -Root $root } | Should Throw
    }
}
