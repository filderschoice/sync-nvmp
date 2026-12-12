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

Describe 'Sync-NvmPackage' {
    function New-Pkg($mods, $name, $ver) {
        $d = Join-Path $mods $name
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $d 'package.json') -Value ('{"name":"' + $name + '","version":"' + $ver + '"}') -Encoding UTF8
    }
    $root = Join-Path $TestDrive 'nvmsync'
    $global:NvmSyncTestRoot = $root
    $src = Join-Path $root 'v18.0.0\node_modules'
    $dst = Join-Path $root 'v20.0.0\node_modules'
    foreach ($n in @('npm', 'corepack', 'typescript', 'eslint', 'yarn', 'rimraf')) { New-Pkg $src $n '1.2.3' }
    New-Pkg $src '@angular/cli' '17.0.0'
    New-Pkg $dst 'yarn' '9.9.9'
    New-Pkg $src 'linked' '0.0.1'
    # linked はジャンクションに置き換える
    Remove-Item -LiteralPath (Join-Path $src 'linked') -Recurse -Force
    New-Pkg (Join-Path $TestDrive 'linktarget') 'x' '0.0.1'
    New-Item -ItemType Junction -Path (Join-Path $src 'linked') -Value (Join-Path $TestDrive 'linktarget\x') | Out-Null

    Context 'case' {
    It '差分だけを npm install -g する（npm・corepack・導入済み・リンクは除く）' {
            InModuleScope NvmPackageSync {
                $root = $global:NvmSyncTestRoot
                Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
                Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $root
                Assert-MockCalled Invoke-NpmExe -Times 4 -Exactly
                foreach ($n in @('typescript', 'eslint', 'rimraf', '@angular/cli')) {
                    Assert-MockCalled Invoke-NpmExe -Times 1 -Exactly -ParameterFilter { ($Arguments -join ' ') -eq "install -g $n" }
                }
                Assert-MockCalled Invoke-NpmExe -Times 4 -Exactly -ParameterFilter { $NodeHome -eq (Join-Path $global:NvmSyncTestRoot 'v20.0.0') }
            }
        }
    }
    Context 'case' {
    It '-Exclude で除外を追加できる' {
            InModuleScope NvmPackageSync {
                $root = $global:NvmSyncTestRoot
                Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
                Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $root -Exclude 'ESLint', 'rimraf'
                Assert-MockCalled Invoke-NpmExe -Times 2 -Exactly
                Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly -ParameterFilter { ($Arguments -join ' ') -eq 'install -g eslint' }
            }
        }
    }
    Context 'case' {
    It '-PreserveVersion で name@version を指定する' {
            InModuleScope NvmPackageSync {
                $root = $global:NvmSyncTestRoot
                Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
                Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $root -PreserveVersion
                Assert-MockCalled Invoke-NpmExe -Times 1 -Exactly -ParameterFilter { ($Arguments -join ' ') -eq 'install -g @angular/cli@17.0.0' }
                Assert-MockCalled Invoke-NpmExe -Times 1 -Exactly -ParameterFilter { ($Arguments -join ' ') -eq 'install -g typescript@1.2.3' }
            }
        }
    }
    Context 'case' {
    It '-WhatIf では npm を呼ばない' {
            InModuleScope NvmPackageSync {
                $root = $global:NvmSyncTestRoot
                Mock Invoke-NpmExe { throw '呼ばれてはならない' }
                Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $root -WhatIf
                Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly
            }
        }
    }
    Context 'case' {
    It 'From と To が同じならエラー' {
            InModuleScope NvmPackageSync {
                $root = $global:NvmSyncTestRoot
                { Sync-NvmPackage -From '18.0.0' -To 'v18.0.0' -Root $root } | Should Throw
            }
        }
    }
    Context 'case' {
    It 'From または To が未インストールならエラー' {
            InModuleScope NvmPackageSync {
                $root = $global:NvmSyncTestRoot
                { Sync-NvmPackage -From '18.0.0' -To '99.0.0' -Root $root } | Should Throw
                { Sync-NvmPackage -From '98.0.0' -To '20.0.0' -Root $root } | Should Throw
            }
        }
    }

    Context 'npm の一部が失敗する' {
        InModuleScope NvmPackageSync {
            $root = $global:NvmSyncTestRoot
            Mock Invoke-NpmExe {
                $spec = $Arguments[2]
                if ($spec -eq 'typescript') { return [pscustomobject]@{ ExitCode = 1; Output = @('boom') } }
                if ($spec -eq 'eslint') { throw '起動失敗' }
                [pscustomobject]@{ ExitCode = 0; Output = @() }
            }
            $out = Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $root -ErrorAction SilentlyContinue -ErrorVariable errs 6>&1
            $global:NvmSyncOut = $out
            $global:NvmSyncErrs = @($errs)
        }
        $objs = @($global:NvmSyncOut | Where-Object { $_ -is [pscustomobject] })
        $info = @($global:NvmSyncOut | Where-Object { $_ -is [System.Management.Automation.InformationRecord] })

        It '失敗しても後続のパッケージを処理する' {
            ($objs | Where-Object Name -eq 'rimraf').Status | Should Be 'Installed'
            ($objs | Where-Object Name -eq '@angular/cli').Status | Should Be 'Installed'
        }
        It '失敗は Status Failed と Message を持つ（非0終了と例外の両方）' {
            ($objs | Where-Object Name -eq 'typescript').Status | Should Be 'Failed'
            ($objs | Where-Object Name -eq 'typescript').Message | Should Match '終了コード 1'
            ($objs | Where-Object Name -eq 'eslint').Status | Should Be 'Failed'
            ($objs | Where-Object Name -eq 'eslint').Message | Should Match '起動失敗'
        }
        It '除外・導入済み・リンクは Excluded / Skipped' {
            ($objs | Where-Object Name -eq 'npm').Status | Should Be 'Excluded'
            ($objs | Where-Object Name -eq 'corepack').Status | Should Be 'Excluded'
            ($objs | Where-Object Name -eq 'yarn').Status | Should Be 'Skipped'
            ($objs | Where-Object Name -eq 'x').Status | Should Be 'Skipped'
        }
        It '要約を Information ストリームへ件数付きで出す' {
            $info.Count | Should Be 1
            "$($info[0].MessageData)" | Should Match 'Installed 2 / Skipped 2 / Excluded 2 / Failed 2 / WhatIf 0'
        }
        It '失敗が1件以上なら Write-Error する' {
            @($global:NvmSyncErrs | Where-Object { "$_" -match '2 件のパッケージの同期に失敗' }).Count | Should Be 1
        }
    }
    Context '-WhatIf' {
        InModuleScope NvmPackageSync {
            $root = $global:NvmSyncTestRoot
            Mock Invoke-NpmExe { throw '呼ばれてはならない' }
            $global:NvmSyncWhatIf = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $root -WhatIf 6>$null)
        }
        It '対象は Status WhatIf で出力される' {
            @($global:NvmSyncWhatIf | Where-Object Status -eq 'WhatIf').Count | Should Be 4
        }
    }
}
