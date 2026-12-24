$modulePath = Join-Path $PSScriptRoot '..\src\NvmPackageSync\NvmPackageSync.psd1'
Import-Module $modulePath -Force

Describe 'モジュールの読み込み' {
    It 'Get-NvmRoot が公開される' {
        (Get-Command -Module NvmPackageSync).Name -contains 'Get-NvmRoot' | Should Be $true
    }
    It '内部関数 New-NvmSyncResult は公開されない' {
        @(Get-Command -Module NvmPackageSync | Where-Object Name -eq 'New-NvmSyncResult').Count | Should Be 0
    }
    It '内部関数は公開されない' {
        @(Get-Command -Module NvmPackageSync | Where-Object { $_.Name -like 'Invoke-Nvm*' -and $_.Name -ne 'Invoke-NvmSync' -or $_.Name -eq 'Invoke-NpmExe' }).Count | Should Be 0
    }
}

Describe 'モジュールマニフェスト' {
    $manifest = Join-Path $PSScriptRoot '..\src\NvmPackageSync\NvmPackageSync.psd1'
    It 'Test-ModuleManifest が成功し版は 0.1.1' {
        $m = Test-ModuleManifest -Path $manifest -ErrorAction Stop
        $m.Version.ToString() | Should Be '0.1.1'
    }
    It 'Author・Copyright・LicenseUri・ProjectUri・Tags が公開用の値になっている' {
        $m = Test-ModuleManifest -Path $manifest -ErrorAction Stop
        $m.Author | Should Be 'filderschoice'
        $m.Copyright | Should Be '(c) 2026 filderschoice'
        $m.PrivateData.PSData.LicenseUri | Should Be 'https://github.com/filderschoice/sync-nvmp/blob/main/LICENSE'
        $m.PrivateData.PSData.ProjectUri | Should Be 'https://github.com/filderschoice/sync-nvmp'
        @($m.PrivateData.PSData.Tags | Where-Object { $_ -match '\s' }).Count | Should Be 0
        @($m.PrivateData.PSData.Tags).Count | Should BeGreaterThan 0
    }
    It '公開する関数とエイリアスは変わらない' {
        $m = Test-ModuleManifest -Path $manifest -ErrorAction Stop
        (@($m.ExportedFunctions.Keys) | Sort-Object) -join ',' | Should Be 'Get-NvmGlobalPackage,Get-NvmRoot,Invoke-NvmSync,Sync-NvmPackage'
        (@($m.ExportedAliases.Keys) | Sort-Object) -join ',' | Should Be 'nvmsync'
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
                # -SyncNpmVersion 無指定では npm 自体の入れ替えを呼ばない
                Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly -ParameterFilter { $Arguments[2] -like 'npm@*' }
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

Describe 'Invoke-NvmSync' {
    $root = Join-Path $TestDrive 'nvmwrap'
    New-Item -ItemType Directory -Path (Join-Path $root 'v20.1.0') -Force | Out-Null
    $global:NvmWrapRoot = $root

    It 'エイリアス nvmsync が公開される' {
        (Get-Command nvmsync).ResolvedCommand.Name | Should Be 'Invoke-NvmSync'
    }

    Context '同期元の既定値' {
        InModuleScope NvmPackageSync {
            $script:calls = @()
            Mock Invoke-NvmExe {
                $script:calls += ($Arguments -join ' ')
                if ($Arguments[0] -eq 'current') { return [pscustomobject]@{ ExitCode = 0; Output = @('v18.17.0') } }
                [pscustomobject]@{ ExitCode = 0; Output = @() }
            }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install 20.1.0 -Root $global:NvmWrapRoot
            $global:NvmWrapCalls = $script:calls
        }
        It 'nvm current の結果を From にして nvm install の後に同期する' {
            ($global:NvmWrapCalls -join '|') | Should Be 'current|install 20.1.0'
        }
    }
    Context '同期の呼び出し' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe {
                if ($Arguments[0] -eq 'current') { return [pscustomobject]@{ ExitCode = 0; Output = @('Running version v18.17.0.') } }
                [pscustomobject]@{ ExitCode = 0; Output = @() }
            }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install v20.1.0 -Root $global:NvmWrapRoot -Exclude 'a', 'b' -PreserveVersion
        }
        It 'From 既定・To・Exclude・PreserveVersion を引き渡す' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter {
                    $From -eq '18.17.0' -and $To -eq '20.1.0' -and ($Exclude -join ',') -eq 'a,b' -and $PreserveVersion
                }
            }
        }
    }
    Context '-From 指定' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install 20.1.0 -From 16.0.0 -Root $global:NvmWrapRoot
        }
        It 'nvm current を呼ばず指定の From を使う' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-NvmExe -Times 0 -Exactly -ParameterFilter { $Arguments[0] -eq 'current' }
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { $From -eq '16.0.0' }
            }
        }
    }
    Context 'nvm install の失敗' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe {
                if ($Arguments[0] -eq 'install') { return [pscustomobject]@{ ExitCode = 1; Output = @() } }
                [pscustomobject]@{ ExitCode = 0; Output = @('v18.17.0') }
            }
            Mock Sync-NvmPackage { }
            try { Invoke-NvmSync install 20.1.0 -Root $global:NvmWrapRoot; $global:NvmWrapThrew = $false } catch { $global:NvmWrapThrew = $true }
        }
        It 'エラーにして同期しない' {
            $global:NvmWrapThrew | Should Be $true
            InModuleScope NvmPackageSync { Assert-MockCalled Sync-NvmPackage -Times 0 -Exactly }
        }
    }
    Context '-WhatIf' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe {
                if ($Arguments[0] -eq 'install') { throw '呼ばれてはならない' }
                [pscustomobject]@{ ExitCode = 0; Output = @('v18.17.0') }
            }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install 20.1.0 -Root $global:NvmWrapRoot -WhatIf
        }
        It 'nvm install を実行せず、導入済みなら -WhatIf を付けて同期へ進む' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-NvmExe -Times 0 -Exactly -ParameterFilter { $Arguments[0] -eq 'install' }
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { $WhatIfPreference }
            }
        }
    }
    Context '入力の検証' {
        It 'x.y.z 以外のバージョンはエラー' {
            InModuleScope NvmPackageSync { { Invoke-NvmSync install lts -From 18.0.0 -Root $global:NvmWrapRoot } | Should Throw }
        }
        It 'nvm current が判定できず From も無ければエラー' {
            InModuleScope NvmPackageSync {
                Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @('No current version.') } }
                { Invoke-NvmSync install 20.1.0 -Root $global:NvmWrapRoot } | Should Throw
            }
        }
    }
}

Describe '構文検査スクリプト' {
    $script = (Resolve-Path (Join-Path $PSScriptRoot '..\scripts\check-powershell-syntax.ps1')).Path
    function Invoke-Check($root) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Root $root | Out-Null
        $LASTEXITCODE
    }

    It '対象ファイルが0件なら終了コード1' {
        $r = Join-Path $TestDrive 'empty'
        New-Item -ItemType Directory -Path $r | Out-Null
        Invoke-Check $r | Should Be 1
    }
    It '構文エラーのファイルがあれば終了コード1' {
        $r = Join-Path $TestDrive 'bad'
        New-Item -ItemType Directory -Path (Join-Path $r 'src') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $r 'src\bad.ps1') -Value 'function { (' -Encoding UTF8
        Invoke-Check $r | Should Be 1
    }
    It '正常なファイルだけなら終了コード0' {
        $r = Join-Path $TestDrive 'good'
        New-Item -ItemType Directory -Path (Join-Path $r 'src') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $r 'src\ok.ps1') -Value 'Get-Date | Out-Null' -Encoding UTF8
        Invoke-Check $r | Should Be 0
    }
}

Describe '入力の検証と堅牢性' {
    $root = Join-Path $TestDrive 'nvmharden'
    $global:NvmHardenRoot = $root
    foreach ($v in @('18.0.0', '20.0.0')) { New-Item -ItemType Directory -Path (Join-Path $root "v$v\node_modules") -Force | Out-Null }
    $evil = Join-Path $root 'v18.0.0\node_modules\-g'
    New-Item -ItemType Directory -Path $evil -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $evil 'package.json') -Value '{"name":"-g","version":"1.0.0"}' -Encoding UTF8

    It 'Sync-NvmPackage は x.y.z 以外の From / To を拒否する' {
        InModuleScope NvmPackageSync {
            $r = $global:NvmHardenRoot
            { Sync-NvmPackage -From '..\..\x' -To '20.0.0' -Root $r } | Should Throw
            { Sync-NvmPackage -From '18.0.0' -To '20.0' -Root $r } | Should Throw
            { Get-NvmGlobalPackage -Version '..' -Root $r } | Should Throw
        }
    }
    Context '- で始まるパッケージ名' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            $global:NvmHardenOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NvmHardenRoot 6>$null)
        }
        It 'Failed（理由つき）にして npm を呼ばない' {
            $o = $global:NvmHardenOut | Where-Object Name -eq '-g'
            $o.Status | Should Be 'Failed'
            $o.Message | Should Match 'オプション'
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly }
        }
    }
    It 'Invoke-NvmExe は ErrorActionPreference=Stop でも stderr で例外にせず終了コードを返す' {
        $dir = Join-Path $TestDrive 'fakebin'
        New-Item -ItemType Directory -Path $dir | Out-Null
        Set-Content -LiteralPath (Join-Path $dir 'nvm.cmd') -Value "@echo off`r`necho oops 1>&2`r`nexit /b 3" -Encoding ASCII
        $oldPath = $env:PATH
        $env:PATH = "$dir;$oldPath"
        try {
            InModuleScope NvmPackageSync {
                $ErrorActionPreference = 'Stop'
                $r = Invoke-NvmExe -Arguments @('x')
                $r.ExitCode | Should Be 3
                ($r.Output -join '') | Should Match 'oops'
            }
        } finally { $env:PATH = $oldPath }
    }
}

Describe 'npmrc のコピー' {
    # 内容はトークン形式を含まないダミー文字列にする
    function New-NpmrcRoot($name, $withSrc, $withDst) {
        $r = Join-Path $TestDrive $name
        foreach ($v in @('18.0.0', '20.0.0')) { New-Item -ItemType Directory -Path (Join-Path $r "v$v\node_modules") -Force | Out-Null }
        if ($withSrc) {
            New-Item -ItemType Directory -Path (Join-Path $r 'v18.0.0\etc') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $r 'v18.0.0\etc\npmrc') -Value 'dummy-setting=from-old' -Encoding ASCII
        }
        if ($withDst) {
            New-Item -ItemType Directory -Path (Join-Path $r 'v20.0.0\etc') -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $r 'v20.0.0\etc\npmrc') -Value 'dummy-setting=existing' -Encoding ASCII
        }
        $r
    }
    $global:NpmrcRootCopy = New-NpmrcRoot 'npmrc-copy' $true $false
    $global:NpmrcRootKeep = New-NpmrcRoot 'npmrc-keep' $true $true
    $global:NpmrcRootNone = New-NpmrcRoot 'npmrc-none' $false $false
    $global:NpmrcRootWhatIf = New-NpmrcRoot 'npmrc-whatif' $true $false
    $global:NpmrcRootSkip = New-NpmrcRoot 'npmrc-skip' $true $false
    $global:NpmrcRootFail = New-NpmrcRoot 'npmrc-fail' $true $false
    $global:NpmrcRootRelay = New-NpmrcRoot 'npmrc-relay' $false $false
    # 宛先の etc がファイルで、ディレクトリを作れずコピーに失敗する状態
    Set-Content -LiteralPath (Join-Path $global:NpmrcRootFail 'v20.0.0\etc') -Value 'x' -Encoding ASCII
    # パッケージも置いて Kind の確認に使う
    $pk = Join-Path $global:NpmrcRootCopy 'v18.0.0\node_modules\typescript'
    New-Item -ItemType Directory -Path $pk -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $pk 'package.json') -Value '{"name":"typescript","version":"1.0.0"}' -Encoding UTF8

    Context '旧版に npmrc があり新版に無い' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            $global:NpmrcOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmrcRootCopy 6>$null)
        }
        It 'etc を作って同じ位置へコピーし Installed を返す' {
            $dst = Join-Path $global:NpmrcRootCopy 'v20.0.0\etc\npmrc'
            (Test-Path -LiteralPath $dst) | Should Be $true
            (Get-Content -LiteralPath $dst -Raw).Trim() | Should Be 'dummy-setting=from-old'
            $o = $global:NpmrcOut | Where-Object Kind -eq 'Npmrc'
            $o.Status | Should Be 'Installed'
            $o.Name | Should Be 'npmrc'
        }
        It '既存のパッケージの結果の Kind は Package' {
            ($global:NpmrcOut | Where-Object Name -eq 'typescript').Kind | Should Be 'Package'
        }
    }
    Context '新版に既存の npmrc がある' {
        InModuleScope NvmPackageSync {
            $global:NpmrcOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmrcRootKeep 6>$null)
        }
        It '上書きせず Skipped' {
            ($global:NpmrcOut | Where-Object Kind -eq 'Npmrc').Status | Should Be 'Skipped'
            (Get-Content -LiteralPath (Join-Path $global:NpmrcRootKeep 'v20.0.0\etc\npmrc') -Raw).Trim() | Should Be 'dummy-setting=existing'
        }
    }
    Context '旧版に npmrc が無い' {
        InModuleScope NvmPackageSync {
            $global:NpmrcOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmrcRootNone 6>$null)
        }
        It '結果を出さずコピーもしない' {
            @($global:NpmrcOut | Where-Object Kind -eq 'Npmrc').Count | Should Be 0
            (Test-Path -LiteralPath (Join-Path $global:NpmrcRootNone 'v20.0.0\etc')) | Should Be $false
        }
    }
    Context '-WhatIf' {
        InModuleScope NvmPackageSync {
            $global:NpmrcOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmrcRootWhatIf -WhatIf 6>$null)
        }
        It 'コピーせず Status WhatIf' {
            ($global:NpmrcOut | Where-Object Kind -eq 'Npmrc').Status | Should Be 'WhatIf'
            (Test-Path -LiteralPath (Join-Path $global:NpmrcRootWhatIf 'v20.0.0\etc')) | Should Be $false
        }
    }
    Context '-SkipNpmrc' {
        InModuleScope NvmPackageSync {
            $global:NpmrcOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmrcRootSkip -SkipNpmrc 6>$null)
        }
        It 'コピーせず結果も出さない' {
            @($global:NpmrcOut | Where-Object Kind -eq 'Npmrc').Count | Should Be 0
            (Test-Path -LiteralPath (Join-Path $global:NpmrcRootSkip 'v20.0.0\etc')) | Should Be $false
        }
    }
    Context 'コピーの例外' {
        InModuleScope NvmPackageSync {
            $global:NpmrcOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmrcRootFail -ErrorAction SilentlyContinue -ErrorVariable errs 6>$null)
            $global:NpmrcErrs = @($errs)
        }
        It 'Failed と理由を返し、内容は出さない' {
            $o = $global:NpmrcOut | Where-Object Kind -eq 'Npmrc'
            $o.Status | Should Be 'Failed'
            $o.Message | Should Not BeNullOrEmpty
            $o.Message | Should Not Match 'dummy-setting'
        }
        It '設定の失敗として Write-Error する' {
            @($global:NpmrcErrs | Where-Object { "$_" -match '1 件の設定の同期に失敗' }).Count | Should Be 1
        }
    }
    Context 'Invoke-NvmSync からの中継' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install 20.0.0 -From 18.0.0 -Root $global:NpmrcRootRelay -SkipNpmrc
            Invoke-NvmSync install 20.0.0 -From 18.0.0 -Root $global:NpmrcRootRelay
        }
        It '-SkipNpmrc を引き渡す（未指定なら渡さない）' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { $SkipNpmrc }
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { -not $SkipNpmrc }
            }
        }
    }
}

Describe 'corepack enable の再適用' {
    function New-CorepackRoot($name, $shims, $npmPkgs, $withCorepack) {
        $r = Join-Path $TestDrive $name
        foreach ($v in @('18.0.0', '20.0.0')) { New-Item -ItemType Directory -Path (Join-Path $r "v$v\node_modules") -Force | Out-Null }
        foreach ($s in $shims) { Set-Content -LiteralPath (Join-Path $r "v18.0.0\$s.cmd") -Value '@echo off' -Encoding ASCII }
        foreach ($n in $npmPkgs) {
            $d = Join-Path $r "v18.0.0\node_modules\$n"
            New-Item -ItemType Directory -Path $d -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $d 'package.json') -Value ('{"name":"' + $n + '","version":"1.0.0"}') -Encoding UTF8
        }
        if ($withCorepack) {
            $d = Join-Path $r 'v20.0.0\node_modules\corepack\dist'
            New-Item -ItemType Directory -Path $d -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $d 'corepack.js') -Value '// dummy' -Encoding ASCII
        }
        $r
    }
    $global:CpRoots = @{
        both    = New-CorepackRoot 'cp-both' @('yarn', 'pnpm') @() $true
        yarn    = New-CorepackRoot 'cp-yarn' @('yarn') @() $true
        pnpm    = New-CorepackRoot 'cp-pnpm' @('pnpm') @() $true
        npmyarn = New-CorepackRoot 'cp-npmyarn' @('yarn', 'pnpm') @('yarn') $true
        none    = New-CorepackRoot 'cp-none' @() @() $true
        nocp    = New-CorepackRoot 'cp-nocp' @('yarn') @() $false
        whatif  = New-CorepackRoot 'cp-whatif' @('yarn') @() $true
        skip    = New-CorepackRoot 'cp-skip' @('yarn') @() $true
        fail    = New-CorepackRoot 'cp-fail' @('yarn') @() $true
        throws  = New-CorepackRoot 'cp-throws' @('yarn') @() $true
        relay   = New-CorepackRoot 'cp-relay' @() @() $true
    }

    Context '両方のシム' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.both 6>$null)
        }
        It '検出した両方の名前と --install-directory で起動し Installed' {
            $o = $global:CpOut | Where-Object Kind -eq 'Corepack'
            $o.Status | Should Be 'Installed'
            $o.Name | Should Be 'corepack'
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-CorepackExe -Times 1 -Exactly -ParameterFilter {
                    $NodeHome -eq (Join-Path $global:CpRoots.both 'v20.0.0') -and
                    ($Arguments -join '|') -eq ('enable|--install-directory|' + (Join-Path $global:CpRoots.both 'v20.0.0') + '|yarn|pnpm')
                }
            }
        }
    }
    Context 'yarn のみ' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.yarn 6>$null | Out-Null
        }
        It 'yarn だけを渡す' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-CorepackExe -Times 1 -Exactly -ParameterFilter { $Arguments[-1] -eq 'yarn' -and $Arguments.Count -eq 4 }
            }
        }
    }
    Context 'pnpm のみ' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.pnpm 6>$null | Out-Null
        }
        It 'pnpm だけを渡す' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-CorepackExe -Times 1 -Exactly -ParameterFilter { $Arguments[-1] -eq 'pnpm' -and $Arguments.Count -eq 4 }
            }
        }
    }
    Context 'npm で入れた yarn' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Mock Invoke-CorepackExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.npmyarn 6>$null | Out-Null
        }
        It 'yarn は対象外で pnpm だけを corepack に渡す' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-CorepackExe -Times 1 -Exactly -ParameterFilter { $Arguments[-1] -eq 'pnpm' -and $Arguments.Count -eq 4 }
            }
        }
    }
    Context 'シムが無い' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { throw '呼ばれてはならない' }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.none 6>$null)
        }
        It '結果を出さず corepack を呼ばない' {
            @($global:CpOut | Where-Object Kind -eq 'Corepack').Count | Should Be 0
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-CorepackExe -Times 0 -Exactly }
        }
    }
    Context '新版に corepack が無い' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { throw '呼ばれてはならない' }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.nocp 6>$null)
        }
        It '失敗ではなく Skipped（同梱されていない旨）' {
            $o = $global:CpOut | Where-Object Kind -eq 'Corepack'
            $o.Status | Should Be 'Skipped'
            $o.Message | Should Match '同梱されていません'
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-CorepackExe -Times 0 -Exactly }
        }
    }
    Context '-WhatIf' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { throw '呼ばれてはならない' }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.whatif -WhatIf 6>$null)
        }
        It 'Status WhatIf で corepack を呼ばない' {
            ($global:CpOut | Where-Object Kind -eq 'Corepack').Status | Should Be 'WhatIf'
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-CorepackExe -Times 0 -Exactly }
        }
    }
    Context '-SkipCorepack' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { throw '呼ばれてはならない' }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.skip -SkipCorepack 6>$null)
        }
        It '結果を出さず corepack を呼ばない' {
            @($global:CpOut | Where-Object Kind -eq 'Corepack').Count | Should Be 0
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-CorepackExe -Times 0 -Exactly }
        }
    }
    Context '非0終了' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { [pscustomobject]@{ ExitCode = 2; Output = @('boom') } }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.fail -ErrorAction SilentlyContinue -ErrorVariable errs 6>$null)
            $global:CpErrs = @($errs)
        }
        It 'Failed（終了コード）と設定の失敗の Write-Error' {
            $o = $global:CpOut | Where-Object Kind -eq 'Corepack'
            $o.Status | Should Be 'Failed'
            $o.Message | Should Match '終了コード 2'
            @($global:CpErrs | Where-Object { "$_" -match '1 件の設定の同期に失敗' }).Count | Should Be 1
        }
    }
    Context '起動の例外' {
        InModuleScope NvmPackageSync {
            Mock Invoke-CorepackExe { throw '起動失敗' }
            $global:CpOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:CpRoots.throws -ErrorAction SilentlyContinue 6>$null)
        }
        It 'Failed と理由' {
            $o = $global:CpOut | Where-Object Kind -eq 'Corepack'
            $o.Status | Should Be 'Failed'
            $o.Message | Should Match '起動失敗'
        }
    }
    Context 'Invoke-NvmSync からの中継' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install 20.0.0 -From 18.0.0 -Root $global:CpRoots.relay -SkipCorepack
            Invoke-NvmSync install 20.0.0 -From 18.0.0 -Root $global:CpRoots.relay
        }
        It '-SkipCorepack を引き渡す（未指定なら渡さない）' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { $SkipCorepack }
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { -not $SkipCorepack }
            }
        }
    }
    It 'Invoke-CorepackExe は公開されない' {
        @(Get-Command -Module NvmPackageSync | Where-Object Name -eq 'Invoke-CorepackExe').Count | Should Be 0
    }
    It 'Invoke-CorepackExe は corepack.js が無ければ例外' {
        InModuleScope NvmPackageSync {
            { Invoke-CorepackExe -NodeHome (Join-Path $global:CpRoots.nocp 'v20.0.0') -Arguments @('enable') } | Should Throw
        }
    }
}

Describe 'npm 自体のバージョン追従' {
    function New-NpmVerRoot($name, $oldJson, $newJson) {
        $r = Join-Path $TestDrive $name
        foreach ($v in @('18.0.0', '20.0.0')) { New-Item -ItemType Directory -Path (Join-Path $r "v$v\node_modules\npm") -Force | Out-Null }
        if ($oldJson) { Set-Content -LiteralPath (Join-Path $r 'v18.0.0\node_modules\npm\package.json') -Value $oldJson -Encoding UTF8 }
        if ($newJson) { Set-Content -LiteralPath (Join-Path $r 'v20.0.0\node_modules\npm\package.json') -Value $newJson -Encoding UTF8 }
        $r
    }
    $old = '{"name":"npm","version":"9.8.1"}'
    $new = '{"name":"npm","version":"10.2.4"}'
    $global:NpmVerRoots = @{
        diff    = New-NpmVerRoot 'nv-diff' $old $new
        pre     = New-NpmVerRoot 'nv-pre' '{"name":"npm","version":"9.8.1-beta.1"}' $new
        same    = New-NpmVerRoot 'nv-same' $old $old
        off     = New-NpmVerRoot 'nv-off' $old $new
        whatif  = New-NpmVerRoot 'nv-whatif' $old $new
        fail    = New-NpmVerRoot 'nv-fail' $old $new
        throws  = New-NpmVerRoot 'nv-throws' $old $new
        missing = New-NpmVerRoot 'nv-missing' $null $new
        bad     = New-NpmVerRoot 'nv-bad' '{"name":"npm","version":"9.8.1 --foo"}' $new
        newline = New-NpmVerRoot 'nv-newline' '{"name":"npm","version":"9.8.1\n"}' $new
        relay   = New-NpmVerRoot 'nv-relay' $old $new
    }

    Context '旧版と異なる' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            $global:NvOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.diff -SyncNpmVersion 6>$null)
        }
        It '新版へ install -g npm@<旧バージョン> を引数配列で実行し Installed' {
            $o = $global:NvOut | Where-Object Kind -eq 'NpmVersion'
            $o.Status | Should Be 'Installed'
            $o.Name | Should Be 'npm'
            $o.Version | Should Be '9.8.1'
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-NpmExe -Times 1 -Exactly -ParameterFilter {
                    $NodeHome -eq (Join-Path $global:NpmVerRoots.diff 'v20.0.0') -and ($Arguments -join '|') -eq 'install|-g|npm@9.8.1'
                }
            }
        }
    }
    Context 'プレリリース接尾辞' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.pre -SyncNpmVersion 6>$null | Out-Null
        }
        It '接尾辞つきのバージョンも指定できる' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Invoke-NpmExe -Times 1 -Exactly -ParameterFilter { $Arguments[2] -eq 'npm@9.8.1-beta.1' }
            }
        }
    }
    Context '同一バージョン' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { throw '呼ばれてはならない' }
            $global:NvOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.same -SyncNpmVersion 6>$null)
        }
        It 'Skipped で npm を呼ばない' {
            ($global:NvOut | Where-Object Kind -eq 'NpmVersion').Status | Should Be 'Skipped'
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly }
        }
    }
    Context 'スイッチ未指定' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { throw '呼ばれてはならない' }
            $global:NvOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.off 6>$null)
        }
        It '結果を出さず npm を呼ばない' {
            @($global:NvOut | Where-Object Kind -eq 'NpmVersion').Count | Should Be 0
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly }
        }
    }
    Context '-WhatIf' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { throw '呼ばれてはならない' }
            $global:NvOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.whatif -SyncNpmVersion -WhatIf 6>$null)
        }
        It 'Status WhatIf で npm を呼ばない' {
            ($global:NvOut | Where-Object Kind -eq 'NpmVersion').Status | Should Be 'WhatIf'
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly }
        }
    }
    Context '失敗' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { [pscustomobject]@{ ExitCode = 1; Output = @('boom') } }
            $global:NvOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.fail -SyncNpmVersion -ErrorAction SilentlyContinue -ErrorVariable errs 6>$null)
            $global:NvErrs = @($errs)
            Mock Invoke-NpmExe { throw '起動失敗' }
            $global:NvOut2 = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.throws -SyncNpmVersion -ErrorAction SilentlyContinue 6>$null)
        }
        It '非0終了は Failed（終了コード）で設定の失敗を Write-Error する' {
            $o = $global:NvOut | Where-Object Kind -eq 'NpmVersion'
            $o.Status | Should Be 'Failed'
            $o.Message | Should Match '終了コード 1'
            @($global:NvErrs | Where-Object { "$_" -match '1 件の設定の同期に失敗' }).Count | Should Be 1
        }
        It '例外は Failed と理由' {
            $o = $global:NvOut2 | Where-Object Kind -eq 'NpmVersion'
            $o.Status | Should Be 'Failed'
            $o.Message | Should Match '起動失敗'
        }
    }
    Context '旧版の version が読めない・不正' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NpmExe { throw '呼ばれてはならない' }
            $global:NvOut = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.missing -SyncNpmVersion -ErrorAction SilentlyContinue 6>$null)
            $global:NvOut2 = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.bad -SyncNpmVersion -ErrorAction SilentlyContinue 6>$null)
        }
        It 'package.json が無ければ Failed' {
            ($global:NvOut | Where-Object Kind -eq 'NpmVersion').Status | Should Be 'Failed'
        }
        It '末尾に改行があるバージョンは拒否する' {
            InModuleScope NvmPackageSync {
                Mock Invoke-NpmExe { throw '呼ばれてはならない' }
                $o = @(Sync-NvmPackage -From '18.0.0' -To '20.0.0' -Root $global:NpmVerRoots.newline -SyncNpmVersion -ErrorAction SilentlyContinue 6>$null) | Where-Object Kind -eq 'NpmVersion'
                $o.Status | Should Be 'Failed'
                Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly
            }
        }
        It '形式不正なら Failed で npm を呼ばない' {
            ($global:NvOut2 | Where-Object Kind -eq 'NpmVersion').Status | Should Be 'Failed'
            InModuleScope NvmPackageSync { Assert-MockCalled Invoke-NpmExe -Times 0 -Exactly }
        }
    }
    Context 'Invoke-NvmSync からの中継' {
        InModuleScope NvmPackageSync {
            Mock Invoke-NvmExe { [pscustomobject]@{ ExitCode = 0; Output = @() } }
            Mock Sync-NvmPackage { }
            Invoke-NvmSync install 20.0.0 -From 18.0.0 -Root $global:NpmVerRoots.relay -SyncNpmVersion
            Invoke-NvmSync install 20.0.0 -From 18.0.0 -Root $global:NpmVerRoots.relay
        }
        It '-SyncNpmVersion を引き渡す（未指定なら渡さない）' {
            InModuleScope NvmPackageSync {
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { $SyncNpmVersion }
                Assert-MockCalled Sync-NvmPackage -Times 1 -Exactly -ParameterFilter { -not $SyncNpmVersion }
            }
        }
    }
}

Describe '構文検査スクリプト（scripts 配下）' {
    It 'scripts 配下の構文エラーも検出する' {
        $script = (Resolve-Path (Join-Path $PSScriptRoot '..\scripts\check-powershell-syntax.ps1')).Path
        $r = Join-Path $TestDrive 'scriptsbad'
        New-Item -ItemType Directory -Path (Join-Path $r 'scripts') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $r 'scripts\bad.ps1') -Value 'function { (' -Encoding UTF8
        & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Root $r | Out-Null
        $LASTEXITCODE | Should Be 1
    }
}

Describe 'install.ps1' {
    $script = (Resolve-Path (Join-Path $PSScriptRoot '..\scripts\install.ps1')).Path
    $repoSrc = (Resolve-Path (Join-Path $PSScriptRoot '..\src\NvmPackageSync')).Path
    function IsJunction($p) { [bool]((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) }

    It '既定はジャンクションで配置し、リンク先のモジュールが見える' {
        $m = Join-Path $TestDrive 'm1'
        $r = @(& $script -ModulesRoot $m)
        $r.Count | Should Be 1
        $r[0].Status | Should Be 'Installed'
        $r[0].Mode | Should Be 'Junction'
        IsJunction (Join-Path $m 'NvmPackageSync') | Should Be $true
        Test-Path (Join-Path $m 'NvmPackageSync\NvmPackageSync.psd1') | Should Be $true
    }
    It '-Copy はコピーで配置する（ジャンクションではない）' {
        $m = Join-Path $TestDrive 'm2'
        $r = @(& $script -ModulesRoot $m -Copy)
        $r[0].Mode | Should Be 'Copy'
        $r[0].Status | Should Be 'Installed'
        IsJunction (Join-Path $m 'NvmPackageSync') | Should Be $false
        Test-Path (Join-Path $m 'NvmPackageSync\NvmPackageSync.psm1') | Should Be $true
    }
    It '既存は上書きせず Skipped にして警告する' {
        $m = Join-Path $TestDrive 'm3'
        $d = Join-Path $m 'NvmPackageSync'
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $d 'marker.txt') -Value 'x'
        $r = @(& $script -ModulesRoot $m -WarningAction SilentlyContinue)
        $r[0].Status | Should Be 'Skipped'
        Test-Path (Join-Path $d 'marker.txt') | Should Be $true
        IsJunction $d | Should Be $false
    }
    It '-Force で既存（実ディレクトリ）を置き換える' {
        $m = Join-Path $TestDrive 'm4'
        $d = Join-Path $m 'NvmPackageSync'
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $d 'NvmPackageSync.psd1') -Value '@{}'
        Set-Content -LiteralPath (Join-Path $d 'marker.txt') -Value 'x'
        $r = @(& $script -ModulesRoot $m -Force)
        $r[0].Status | Should Be 'Replaced'
        Test-Path (Join-Path $d 'marker.txt') | Should Be $false
        IsJunction $d | Should Be $true
    }
    It '-Force で既存のジャンクションを置き換えてもリンク先は消えない' {
        $m = Join-Path $TestDrive 'm5'
        $target = Join-Path $TestDrive 'm5target'
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        Copy-Item -Path (Join-Path $repoSrc '*') -Destination $target
        New-Item -ItemType Directory -Path $m -Force | Out-Null
        New-Item -ItemType Junction -Path (Join-Path $m 'NvmPackageSync') -Target $target | Out-Null
        $r = @(& $script -ModulesRoot $m -Force -Copy)
        $r[0].Status | Should Be 'Replaced'
        Test-Path (Join-Path $target 'NvmPackageSync.psd1') | Should Be $true
        IsJunction (Join-Path $m 'NvmPackageSync') | Should Be $false
    }
    It '-WhatIf では何も作らない' {
        $m = Join-Path $TestDrive 'm6'
        $r = @(& $script -ModulesRoot $m -WhatIf)
        $r[0].Status | Should Be 'WhatIf'
        Test-Path $m | Should Be $false
    }
    It '相対パスの -ModulesRoot も現在の場所を基準に配置する' {
        $base = Join-Path $TestDrive 'rel1'
        New-Item -ItemType Directory -Path $base -Force | Out-Null
        Push-Location $base
        try { $r = @(& $script -ModulesRoot '.\mods' -Copy) } finally { Pop-Location }
        Test-Path (Join-Path $base 'mods\NvmPackageSync\NvmPackageSync.psd1') | Should Be $true
        $r[0].Path | Should Be (Join-Path $base 'mods\NvmPackageSync')
    }
    It '-Force でも psd1 の無い実ディレクトリは置き換えず Skipped にする' {
        $m = Join-Path $TestDrive 'f1'
        $d = Join-Path $m 'NvmPackageSync'
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $d 'keep.txt') -Value 'x'
        $r = @(& $script -ModulesRoot $m -Force -WarningAction SilentlyContinue)
        $r[0].Status | Should Be 'Skipped'
        Test-Path (Join-Path $d 'keep.txt') | Should Be $true
    }
    It '既存あり + -Force -WhatIf では何も変わらない' {
        $m = Join-Path $TestDrive 'f2'
        & $script -ModulesRoot $m -Copy | Out-Null
        $d = Join-Path $m 'NvmPackageSync'
        Set-Content -LiteralPath (Join-Path $d 'marker.txt') -Value 'x'
        $r = @(& $script -ModulesRoot $m -Force -WhatIf)
        $r[0].Status | Should Be 'WhatIf'
        Test-Path (Join-Path $d 'marker.txt') | Should Be $true
        @(Get-ChildItem -LiteralPath $m -Force).Count | Should Be 1
    }
    It '既存のジャンクションを既定のジャンクションで置き換えられる' {
        $m = Join-Path $TestDrive 'f3'
        & $script -ModulesRoot $m | Out-Null
        $r = @(& $script -ModulesRoot $m -Force)
        $r[0].Status | Should Be 'Replaced'
        IsJunction (Join-Path $m 'NvmPackageSync') | Should Be $true
        @(Get-ChildItem -LiteralPath $m -Force).Count | Should Be 1
    }
    It '配置に失敗したら旧版が元のまま残り、退避も残らない' {
        $m = Join-Path $TestDrive 'f4'
        $src = Join-Path $TestDrive 'f4src'
        New-Item -ItemType Directory -Path $src -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src 'NvmPackageSync.psd1') -Value '@{}'
        Set-Content -LiteralPath (Join-Path $src 'locked.txt') -Value 'x'
        & $script -ModulesRoot $m -Copy | Out-Null
        $d = Join-Path $m 'NvmPackageSync'
        Set-Content -LiteralPath (Join-Path $d 'old.txt') -Value 'old'
        $fs = [System.IO.File]::Open((Join-Path $src 'locked.txt'), 'Open', 'Read', 'None')
        try {
            { & $script -ModulesRoot $m -Copy -Force -SourcePath $src } | Should Throw 'locked.txt'
        } finally { $fs.Dispose() }
        Test-Path (Join-Path $d 'old.txt') | Should Be $true
        @(Get-ChildItem -LiteralPath $m -Force).Count | Should Be 1
    }
    It '配置先がモジュールの元と同一・包含関係ならエラー（元のディレクトリは変わらない）' {
        # 元 = <root>\NvmPackageSync（配置先と同一）
        $r1 = Join-Path $TestDrive 'c1'
        $src1 = Join-Path $r1 'NvmPackageSync'
        New-Item -ItemType Directory -Path $src1 -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src1 'NvmPackageSync.psd1') -Value '@{}'
        { & $script -ModulesRoot $r1 -SourcePath $src1 -Force } | Should Throw '同一または包含'
        Test-Path (Join-Path $src1 'NvmPackageSync.psd1') | Should Be $true
        # 元が配置先の子孫（元 = <root>\NvmPackageSync\sub）
        $r2 = Join-Path $TestDrive 'c2'
        $src2 = Join-Path $r2 'NvmPackageSync\sub'
        New-Item -ItemType Directory -Path $src2 -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src2 'NvmPackageSync.psd1') -Value '@{}'
        { & $script -ModulesRoot $r2 -SourcePath $src2 -Force } | Should Throw '同一または包含'
        Test-Path (Join-Path $src2 'NvmPackageSync.psd1') | Should Be $true
        # 配置先が元の子孫（元 = c3、root = c3、dest = c3\NvmPackageSync）
        $src3 = Join-Path $TestDrive 'c3'
        New-Item -ItemType Directory -Path $src3 -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src3 'NvmPackageSync.psd1') -Value '@{}'
        { & $script -ModulesRoot $src3 -SourcePath $src3 } | Should Throw '同一または包含'
        Test-Path (Join-Path $src3 'NvmPackageSync') | Should Be $false
        # 無関係な場所なら通る
        $src4 = Join-Path $TestDrive 'c4src'
        New-Item -ItemType Directory -Path $src4 -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src4 'NvmPackageSync.psd1') -Value '@{}'
        { & $script -ModulesRoot (Join-Path $TestDrive 'c4mods') -SourcePath $src4 -Copy } | Should Not Throw
    }
    It 'モジュールの元が無ければエラーで、何も作らない' {
        $m = Join-Path $TestDrive 'm7'
        { & $script -ModulesRoot $m -SourcePath (Join-Path $TestDrive 'nosuch') } | Should Throw
        Test-Path $m | Should Be $false
    }
    It 'powershell.exe -File でも既定の SourcePath が解決されて配置できる（BL-021）' {
        $m = Join-Path $TestDrive 'm9'
        $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -ModulesRoot $m -Copy 2>&1
        $LASTEXITCODE | Should Be 0
        Test-Path (Join-Path $m 'NvmPackageSync\NvmPackageSync.psd1') | Should Be $true
    }
    It 'powershell.exe -File -WhatIf でも既定の SourcePath が解決され何も作られない（BL-021）' {
        $m = Join-Path $TestDrive 'm10'
        & powershell -NoProfile -ExecutionPolicy Bypass -File $script -ModulesRoot $m -WhatIf 2>&1 | Out-Null
        $LASTEXITCODE | Should Be 0
        Test-Path $m | Should Be $false
    }
    It '配置したモジュールは Import-Module でき nvmsync が使える' {
        $m = Join-Path $TestDrive 'm8'
        & $script -ModulesRoot $m -Copy | Out-Null
        $out = & powershell -NoProfile -Command "Import-Module '$m\NvmPackageSync\NvmPackageSync.psd1'; (Get-Command nvmsync).Name"
        $out | Should Be 'nvmsync'
    }
}

Describe 'install.ps1 の Zone.Identifier の検出と解除' {
    $script = (Resolve-Path (Join-Path $PSScriptRoot '..\scripts\install.ps1')).Path
    $repoSrc = (Resolve-Path (Join-Path $PSScriptRoot '..\src\NvmPackageSync')).Path
    # 印は TestDrive へ複製した元にだけ付ける（リポジトリのファイルは変更しない）
    function New-Source($name, $zoneId) {
        $src = Join-Path $TestDrive $name
        New-Item -ItemType Directory -Path $src -Force | Out-Null
        Copy-Item -Path (Join-Path $repoSrc '*') -Destination $src
        if ($null -ne $zoneId) {
            Get-ChildItem -LiteralPath $src -File | ForEach-Object {
                Set-Content -LiteralPath $_.FullName -Stream Zone.Identifier -Value '[ZoneTransfer]', "ZoneId=$zoneId"
            }
        }
        $src
    }
    function Test-Mark($dir) {
        [bool](@('NvmPackageSync.psd1', 'NvmPackageSync.psm1' | Where-Object {
            Get-Item -LiteralPath (Join-Path $dir $_) -Stream Zone.Identifier -ErrorAction SilentlyContinue
        }).Count)
    }

    It '印があれば解除コマンドつきで警告し、印は残す（-Copy）' {
        $src = New-Source 'z1src' 3
        $m = Join-Path $TestDrive 'z1'
        $r = @(& $script -ModulesRoot $m -SourcePath $src -Copy -WarningVariable w -WarningAction SilentlyContinue)
        $r[0].Status | Should Be 'Installed'
        $w.Count | Should Be 1
        "$($w[0])" | Should Match 'Unblock-File -LiteralPath'
        Test-Mark (Join-Path $m 'NvmPackageSync') | Should Be $true
    }
    It '-Unblock は配置先の印を消し、-Copy の元は変えない' {
        $src = New-Source 'z2src' 3
        $m = Join-Path $TestDrive 'z2'
        & $script -ModulesRoot $m -SourcePath $src -Copy -Unblock -WarningVariable w -WarningAction SilentlyContinue | Out-Null
        $w.Count | Should Be 0
        Test-Mark (Join-Path $m 'NvmPackageSync') | Should Be $false
        Test-Mark $src | Should Be $true
    }
    It '-WhatIf -Unblock では警告するが何も変更しない' {
        $src = New-Source 'z3src' 3
        $m = Join-Path $TestDrive 'z3'
        & $script -ModulesRoot $m -SourcePath $src -Unblock -WhatIf -WarningVariable w -WarningAction SilentlyContinue | Out-Null
        $w.Count | Should Be 1
        Test-Mark $src | Should Be $true
        Test-Path $m | Should Be $false
    }
    It '印が無ければ警告しない' {
        $src = New-Source 'z4src' $null
        & $script -ModulesRoot (Join-Path $TestDrive 'z4') -SourcePath $src -Copy -WarningVariable w -WarningAction SilentlyContinue | Out-Null
        $w.Count | Should Be 0
    }
    It 'ZoneId が 2 以下なら警告しない' {
        $src = New-Source 'z5src' 2
        & $script -ModulesRoot (Join-Path $TestDrive 'z5') -SourcePath $src -Copy -WarningVariable w -WarningAction SilentlyContinue | Out-Null
        $w.Count | Should Be 0
    }
    It 'ジャンクション配置でもリンク先を示して警告し、-Unblock で元の印を消す' {
        $src = New-Source 'z6src' 4
        $m = Join-Path $TestDrive 'z6'
        & $script -ModulesRoot $m -SourcePath $src -WarningVariable w -WarningAction SilentlyContinue | Out-Null
        "$($w[0])" | Should Match 'ジャンクション'
        Test-Mark $src | Should Be $true
        & $script -ModulesRoot $m -SourcePath $src -Unblock -WarningVariable w2 -WarningAction SilentlyContinue | Out-Null
        Test-Mark $src | Should Be $false
        "$($w2 -join ' ')" | Should Match 'リンク先 .*z6src のファイルを書き換えました'
    }
    It '導入済み（Skipped）の配置先に印があれば警告し、-Unblock で解除する' {
        $src = New-Source 'z7src' 3
        $m = Join-Path $TestDrive 'z7'
        $d = Join-Path $m 'NvmPackageSync'
        & $script -ModulesRoot $m -SourcePath $src -Copy -WarningAction SilentlyContinue | Out-Null
        $r = @(& $script -ModulesRoot $m -SourcePath $src -Copy -WarningVariable w -WarningAction SilentlyContinue)
        $r[0].Status | Should Be 'Skipped'
        "$($w -join ' ')" | Should Match 'Unblock-File'
        Test-Mark $d | Should Be $true
        $r = @(& $script -ModulesRoot $m -SourcePath $src -Copy -Unblock -WarningAction SilentlyContinue)
        $r[0].Status | Should Be 'Skipped'
        Test-Mark $d | Should Be $false
    }
    It 'psd1・psm1 以外のファイルの印は残す' {
        $src = New-Source 'z10src' 3
        $extra = Join-Path $src 'extra.txt'
        Set-Content -LiteralPath $extra -Value 'x'
        Set-Content -LiteralPath $extra -Stream Zone.Identifier -Value '[ZoneTransfer]', 'ZoneId=3'
        $m = Join-Path $TestDrive 'z10'
        & $script -ModulesRoot $m -SourcePath $src -Copy -Unblock | Out-Null
        $d = Join-Path $m 'NvmPackageSync'
        Test-Mark $d | Should Be $false
        @(Get-Item -LiteralPath (Join-Path $d 'extra.txt') -Stream Zone.Identifier -ErrorAction SilentlyContinue).Count | Should Be 1
    }
    It 'psd1 の無い配置先は対象外で、警告も解除もしない' {
        $src = New-Source 'z11src' $null
        $m = Join-Path $TestDrive 'z11'
        $d = Join-Path $m 'NvmPackageSync'
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        $psm1 = Join-Path $d 'NvmPackageSync.psm1'
        Set-Content -LiteralPath $psm1 -Value 'x'
        Set-Content -LiteralPath $psm1 -Stream Zone.Identifier -Value '[ZoneTransfer]', 'ZoneId=3'
        $r = @(& $script -ModulesRoot $m -SourcePath $src -Unblock -WarningAction SilentlyContinue)
        $r[0].Message | Should Not Match 'Unblock-File'
        @(Get-Item -LiteralPath $psm1 -Stream Zone.Identifier -ErrorAction SilentlyContinue).Count | Should Be 1
    }
    It '導入済みや -Force への -WhatIf -Unblock では何も変わらない' {
        $src = New-Source 'z12src' 3
        $m = Join-Path $TestDrive 'z12'
        $d = Join-Path $m 'NvmPackageSync'
        & $script -ModulesRoot $m -SourcePath $src -Copy -WarningAction SilentlyContinue | Out-Null
        foreach ($force in $false, $true) {
            $r = @(& $script -ModulesRoot $m -SourcePath $src -Copy -Force:$force -Unblock -WhatIf -WarningVariable w -WarningAction SilentlyContinue)
            "$($w -join ' ')" | Should Match '今回は解除していません'
            "$($w -join ' ')" | Should Not Match '-Unblock を付けて'
            Test-Mark $d | Should Be $true
            Test-Mark $src | Should Be $true
            @(Get-ChildItem -LiteralPath $m -Force).Count | Should Be 1
        }
        "$($w[0])" | Should Match '展開元'
    }
    It '単一引用符と角かっこを含むパスでも表示されたコマンドで解除できる' {
        $src = New-Source 'z13src' 3
        $m = Join-Path $TestDrive "z13 it's [x]"
        $r = @(& $script -ModulesRoot $m -SourcePath $src -Copy -WarningAction SilentlyContinue)
        $d = Join-Path $m 'NvmPackageSync'
        Test-Mark $d | Should Be $true
        Invoke-Expression ([regex]::Match($r[0].Message, 'Unblock-File -LiteralPath .+$').Value)
        Test-Mark $d | Should Be $false
    }
    It '-Force の置き換え後の配置先も調べる' {
        $src = New-Source 'z8src' 3
        $m = Join-Path $TestDrive 'z8'
        & $script -ModulesRoot $m -Copy | Out-Null
        $r = @(& $script -ModulesRoot $m -SourcePath $src -Copy -Force -Unblock)
        $r[0].Status | Should Be 'Replaced'
        Test-Mark (Join-Path $m 'NvmPackageSync') | Should Be $false
    }
    It 'powershell.exe -File -Unblock でも解除できる' {
        $src = New-Source 'z9src' 3
        $m = Join-Path $TestDrive 'z9'
        & powershell -NoProfile -ExecutionPolicy Bypass -File $script -ModulesRoot $m -SourcePath $src -Copy -Unblock 2>&1 | Out-Null
        $LASTEXITCODE | Should Be 0
        Test-Mark (Join-Path $m 'NvmPackageSync') | Should Be $false
    }
}

Describe 'uninstall.ps1' {
    $install = (Resolve-Path (Join-Path $PSScriptRoot '..\scripts\install.ps1')).Path
    $uninstall = (Resolve-Path (Join-Path $PSScriptRoot '..\scripts\uninstall.ps1')).Path

    It 'ジャンクションはリンクだけを削除し、リンク先は残る' {
        $m = Join-Path $TestDrive 'u1'
        $src = Join-Path $TestDrive 'u1src'
        New-Item -ItemType Directory -Path $src -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src 'NvmPackageSync.psd1') -Value '@{}'
        & $install -ModulesRoot $m -SourcePath $src | Out-Null
        $r = @(& $uninstall -ModulesRoot $m)
        $r[0].Status | Should Be 'Removed'
        Test-Path (Join-Path $m 'NvmPackageSync') | Should Be $false
        Test-Path (Join-Path $src 'NvmPackageSync.psd1') | Should Be $true
    }
    It 'コピーは削除する' {
        $m = Join-Path $TestDrive 'u2'
        & $install -ModulesRoot $m -Copy | Out-Null
        $r = @(& $uninstall -ModulesRoot $m)
        $r[0].Status | Should Be 'Removed'
        Test-Path (Join-Path $m 'NvmPackageSync') | Should Be $false
    }
    It '無ければ NotFound で何も変更せず、他のモジュールは残す' {
        $m = Join-Path $TestDrive 'u3'
        New-Item -ItemType Directory -Path (Join-Path $m 'Other') -Force | Out-Null
        $r = @(& $uninstall -ModulesRoot $m)
        $r[0].Status | Should Be 'NotFound'
        Test-Path (Join-Path $m 'Other') | Should Be $true
    }
    It 'psd1 の無い実ディレクトリは削除せず Skipped にする' {
        $m = Join-Path $TestDrive 'u4'
        $d = Join-Path $m 'NvmPackageSync'
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $d 'keep.txt') -Value 'x'
        $r = @(& $uninstall -ModulesRoot $m -WarningAction SilentlyContinue)
        $r[0].Status | Should Be 'Skipped'
        Test-Path (Join-Path $d 'keep.txt') | Should Be $true
    }
    It '-WhatIf では削除しない' {
        $m = Join-Path $TestDrive 'u5'
        & $install -ModulesRoot $m -Copy | Out-Null
        $r = @(& $uninstall -ModulesRoot $m -WhatIf)
        $r[0].Status | Should Be 'WhatIf'
        Test-Path (Join-Path $m 'NvmPackageSync\NvmPackageSync.psd1') | Should Be $true
    }
    It '-WhatIf ではジャンクションのリンクが残る' {
        $m = Join-Path $TestDrive 'u6'
        & $install -ModulesRoot $m | Out-Null
        $r = @(& $uninstall -ModulesRoot $m -WhatIf)
        $r[0].Status | Should Be 'WhatIf'
        Test-Path (Join-Path $m 'NvmPackageSync\NvmPackageSync.psd1') | Should Be $true
    }
    It 'サブディレクトリを持つリンク先は、ジャンクション削除後も残る' {
        $m = Join-Path $TestDrive 'u7'
        $src = Join-Path $TestDrive 'u7src'
        New-Item -ItemType Directory -Path (Join-Path $src 'sub') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $src 'NvmPackageSync.psd1') -Value '@{}'
        Set-Content -LiteralPath (Join-Path $src 'sub\a.txt') -Value 'x'
        & $install -ModulesRoot $m -SourcePath $src | Out-Null
        & $uninstall -ModulesRoot $m | Out-Null
        Test-Path (Join-Path $src 'sub\a.txt') | Should Be $true
    }
    It '相対パスの -ModulesRoot でも取り除ける' {
        $base = Join-Path $TestDrive 'u8'
        & $install -ModulesRoot (Join-Path $base 'mods') -Copy | Out-Null
        Push-Location $base
        try { $r = @(& $uninstall -ModulesRoot '.\mods') } finally { Pop-Location }
        $r[0].Status | Should Be 'Removed'
        Test-Path (Join-Path $base 'mods\NvmPackageSync') | Should Be $false
    }
}
