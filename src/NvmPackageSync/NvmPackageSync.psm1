Set-StrictMode -Version 2.0

# 外部コマンド呼び出しはこの2関数へ集約する（テストでは Mock で差し替える）。
# 戻り値は [pscustomobject]@{ ExitCode = <int>; Output = <string[]> }。

function Invoke-NvmExe {
    [CmdletBinding()]
    param([string[]]$Arguments = @())

    $cmd = Get-Command -Name 'nvm' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) { throw 'nvm コマンドが見つかりません。nvm-windows をインストールし PATH を確認してください。' }
    # 呼び出し元が Stop でも、native の stderr で終了エラー化せず終了コードで判定する
    $ErrorActionPreference = 'Continue'
    $out = & $cmd.Source @Arguments 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($out) }
}

function Invoke-NpmExe {
    # 指定バージョンの node.exe と npm-cli.js を直接起動する（nvm use を要さない）。
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$NodeHome,
        [string[]]$Arguments = @()
    )

    $node = Join-Path $NodeHome 'node.exe'
    $npmCli = Join-Path $NodeHome 'node_modules\npm\bin\npm-cli.js'
    foreach ($p in @($node, $npmCli)) {
        if (-not (Test-Path -LiteralPath $p)) { throw "ファイルが見つかりません: $p" }
    }
    $ErrorActionPreference = 'Continue'
    $out = & $node $npmCli @Arguments 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($out) }
}

function Invoke-CorepackExe {
    # 指定バージョンの node.exe で node_modules\corepack\dist\corepack.js を直接起動する（nvm use を要さない）。
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$NodeHome,
        [string[]]$Arguments = @()
    )

    $node = Join-Path $NodeHome 'node.exe'
    $corepackJs = Join-Path $NodeHome 'node_modules\corepack\dist\corepack.js'
    foreach ($p in @($node, $corepackJs)) {
        if (-not (Test-Path -LiteralPath $p)) { throw "ファイルが見つかりません: $p" }
    }
    $ErrorActionPreference = 'Continue'
    $out = & $node $corepackJs @Arguments 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($out) }
}

function ConvertTo-NvmVersion {
    # x.y.z 形式（先頭の v は可）だけを受け付け、v を除いた文字列を返す（パス組み立てへの逸脱を防ぐ）。
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Version)

    $v = $Version.Trim().TrimStart('v', 'V')
    if ($v -notmatch '^\d+\.\d+\.\d+$') { throw "バージョンは x.y.z 形式で指定してください: $Version" }
    $v
}

function Get-NvmRoot {
    <#
    .SYNOPSIS
        nvm のルートディレクトリを返す。NVM_HOME 環境変数を優先し、無ければ nvm root の出力を解析する。
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $envRoot = $env:NVM_HOME
    if (-not [string]::IsNullOrWhiteSpace($envRoot)) {
        return $envRoot.Trim().TrimEnd('\', '/')
    }

    $result = Invoke-NvmExe -Arguments @('root')
    if ($result.ExitCode -ne 0) { throw "nvm root が失敗しました（終了コード $($result.ExitCode)）。" }

    foreach ($line in $result.Output) {
        $text = "$line".Trim()
        if ($text -match '^(?:Current\s+)?Root\s*:\s*(.+)$') { return $Matches[1].Trim().TrimEnd('\', '/') }
        if ($text -match '^[A-Za-z]:\\') { return $text.TrimEnd('\', '/') }
    }
    throw 'nvm root の出力からルートを解析できませんでした。NVM_HOME 環境変数を設定してください。'
}

function Get-NvmGlobalPackage {
    <#
    .SYNOPSIS
        指定バージョンのグローバル npm パッケージを、node_modules の走査で一覧する（npm は起動しない）。
    .DESCRIPTION
        通常パッケージと @scope 配下のパッケージの package.json から名前とバージョンを読む。
        npm link 由来のリンク（ジャンクション・シンボリックリンク）は IsLink = $true で返す（同期対象にはしない）。
        package.json が無い・読めないものは警告して除く。
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Version,
        [string]$Root
    )

    if ([string]::IsNullOrWhiteSpace($Root)) { $Root = Get-NvmRoot }
    $ver = ConvertTo-NvmVersion -Version $Version
    $versionDir = Join-Path $Root "v$ver"
    if (-not (Test-Path -LiteralPath $versionDir -PathType Container)) {
        throw "Node.js v$ver はインストールされていません: $versionDir"
    }
    $modules = Join-Path $versionDir 'node_modules'
    if (-not (Test-Path -LiteralPath $modules -PathType Container)) { return }

    $candidates = foreach ($dir in Get-ChildItem -LiteralPath $modules -Directory -Force) {
        if ($dir.Name.StartsWith('.')) { continue }
        if ($dir.Name.StartsWith('@')) {
            Get-ChildItem -LiteralPath $dir.FullName -Directory -Force | Where-Object { -not $_.Name.StartsWith('.') }
        } else {
            $dir
        }
    }

    foreach ($dir in $candidates) {
        $isLink = [bool]($dir.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
        $json = Join-Path $dir.FullName 'package.json'
        $pkg = $null
        if (Test-Path -LiteralPath $json -PathType Leaf) {
            try { $pkg = Get-Content -LiteralPath $json -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $pkg = $null }
        }
        if (-not $pkg -or -not ($pkg.PSObject.Properties.Name -contains 'version')) {
            Write-Warning "package.json を読めないためスキップします: $($dir.FullName)"
            continue
        }
        $name = if ($pkg.PSObject.Properties.Name -contains 'name' -and $pkg.name) { [string]$pkg.name }
                elseif ($dir.Parent.Name.StartsWith('@')) { "$($dir.Parent.Name)/$($dir.Name)" }
                else { $dir.Name }
        [pscustomobject]@{
            Name    = $name
            Version = [string]$pkg.version
            IsLink  = $isLink
            Path    = $dir.FullName
        }
    }
}

function New-NvmSyncResult {
    # 同期結果オブジェクト。Kind は結果の種類（Package・Npmrc など）で、件数の要約は Kind を問わず Status で数える。
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Kind,
        [Parameter(Mandatory)][string]$Name,
        [AllowEmptyString()][string]$Version = '',
        [Parameter(Mandatory)][string]$Status,
        [AllowEmptyString()][string]$Message = ''
    )
    [pscustomobject]@{ Name = $Name; Version = $Version; Status = $Status; Message = $Message; Kind = $Kind }
}

function Sync-NvmPackage {
    <#
    .SYNOPSIS
        同期元バージョンのグローバル npm パッケージのうち、同期先に無いものを同期先へインストールする。
    .DESCRIPTION
        同期先の node.exe と npm-cli.js を直接起動して npm install -g を実行する（nvm use は不要）。
        既定はパッケージ名のみ（最新版）、-PreserveVersion で name@version を指定する。
        既定の除外は npm と corepack（-Exclude で追加）。リンク（IsLink）は同期しない。-WhatIf でドライラン。
        パッケージの後に、同期元の etc\npmrc（グローバル npmrc）があれば同期先の同じ位置へコピーする（Kind は Npmrc）。
        同期先に既存の npmrc があれば上書きしない。npmrc は認証情報を含み得るため内容は読まず・表示しない。
        -SkipNpmrc でコピーを行わない。
        続けて corepack enable を再適用する。同期元の直下に yarn.cmd・pnpm.cmd があり、同名のグローバルパッケージが
        同期元の node_modules に無い（npm で入れたものではない）ものを corepack 由来とみなし、同期先の corepack で
        検出した名前だけを有効化する（Kind は Corepack）。同期先に corepack が無ければ Skipped。-SkipCorepack で行わない。
        -SyncNpmVersion 指定時のみ、同期元の npm のバージョンを読み、同期先と異なれば同期先の npm へ
        install -g npm@<同期元のバージョン> を実行する（Kind は NpmVersion。最後に実行する）。
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$From,
        [Parameter(Mandatory)][string]$To,
        [string[]]$Exclude = @(),
        [switch]$PreserveVersion,
        [switch]$SkipNpmrc,
        [switch]$SkipCorepack,
        [switch]$SyncNpmVersion,
        [string]$Root
    )

    if ([string]::IsNullOrWhiteSpace($Root)) { $Root = Get-NvmRoot }
    $fromVer = ConvertTo-NvmVersion -Version $From
    $toVer = ConvertTo-NvmVersion -Version $To
    if ($fromVer -eq $toVer) { throw "同期元と同期先が同じバージョンです: v$fromVer" }
    foreach ($v in @($fromVer, $toVer)) {
        if (-not (Test-Path -LiteralPath (Join-Path $Root "v$v") -PathType Container)) {
            throw "Node.js v$v はインストールされていません。"
        }
    }

    $excluded = @('npm', 'corepack') + @($Exclude) | ForEach-Object { "$_".ToLowerInvariant() }
    $existing = @(Get-NvmGlobalPackage -Version $toVer -Root $Root -WarningAction SilentlyContinue | ForEach-Object { $_.Name.ToLowerInvariant() })
    $nodeHome = Join-Path $Root "v$toVer"
    $results = New-Object System.Collections.Generic.List[object]

    $sourcePackages = @(Get-NvmGlobalPackage -Version $fromVer -Root $Root)
    foreach ($pkg in $sourcePackages) {
        $key = $pkg.Name.ToLowerInvariant()
        $status = $null
        $message = ''
        if ($excluded -contains $key) {
            $status = 'Excluded'; $message = '除外対象'
        } elseif ($pkg.IsLink) {
            $status = 'Skipped'; $message = 'リンク（npm link）のため同期しません'
        } elseif ($existing -contains $key) {
            $status = 'Skipped'; $message = '同期先に導入済み'
        } elseif ($pkg.Name.StartsWith('-')) {
            $status = 'Failed'; $message = 'パッケージ名が - で始まり npm のオプションと解釈されるためインストールしません'
        } else {
            $spec = if ($PreserveVersion) { "$($pkg.Name)@$($pkg.Version)" } else { $pkg.Name }
            if ($PSCmdlet.ShouldProcess("v$toVer", "npm install -g $spec")) {
                try {
                    $r = Invoke-NpmExe -NodeHome $nodeHome -Arguments @('install', '-g', $spec)
                    if ($r.ExitCode -eq 0) { $status = 'Installed'; $message = $spec }
                    else { $status = 'Failed'; $message = "終了コード $($r.ExitCode)" }
                } catch {
                    $status = 'Failed'; $message = $_.Exception.Message
                }
            } else {
                $status = 'WhatIf'; $message = "npm install -g $spec"
            }
        }
        $obj = New-NvmSyncResult -Kind 'Package' -Name $pkg.Name -Version $pkg.Version -Status $status -Message $message
        $results.Add($obj)
        $obj
    }

    if (-not $SkipNpmrc) {
        $npmrcFrom = Join-Path $Root "v$fromVer\etc\npmrc"
        $npmrcTo = Join-Path $Root "v$toVer\etc\npmrc"
        if (Test-Path -LiteralPath $npmrcFrom -PathType Leaf) {
            $status = $null
            $message = ''
            if (Test-Path -LiteralPath $npmrcTo) {
                $status = 'Skipped'; $message = '同期先に npmrc があるため上書きしません'
            } elseif ($PSCmdlet.ShouldProcess("v$toVer", 'etc\npmrc をコピー')) {
                try {
                    $etcDir = Split-Path -Parent $npmrcTo
                    if (-not (Test-Path -LiteralPath $etcDir -PathType Container)) {
                        New-Item -ItemType Directory -Path $etcDir -Force -ErrorAction Stop | Out-Null
                    }
                    # 上書きしない API でコピーする（存在確認との競合や、宛先がリンクの場合の書き換えを防ぐ）
                    $srcFull = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($npmrcFrom)
                    $dstFull = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($npmrcTo)
                    [System.IO.File]::Copy($srcFull, $dstFull, $false)
                    $status = 'Installed'; $message = 'etc\npmrc をコピーしました'
                } catch {
                    if (Test-Path -LiteralPath $npmrcTo) {
                        $status = 'Skipped'; $message = '同期先に npmrc があるため上書きしません'
                    } else {
                        $status = 'Failed'; $message = $_.Exception.Message
                    }
                }
            } else {
                $status = 'WhatIf'; $message = 'etc\npmrc をコピー'
            }
            $obj = New-NvmSyncResult -Kind 'Npmrc' -Name 'npmrc' -Status $status -Message $message
            $results.Add($obj)
            $obj
        }
    }

    if (-not $SkipCorepack) {
        $fromHome = Join-Path $Root "v$fromVer"
        $sourceNames = @($sourcePackages | ForEach-Object { $_.Name.ToLowerInvariant() })
        $shims = @('yarn', 'pnpm' | Where-Object {
                (Test-Path -LiteralPath (Join-Path $fromHome "$_.cmd") -PathType Leaf) -and ($sourceNames -notcontains $_)
            })
        if ($shims.Count -gt 0) {
            $status = $null
            $message = ''
            $corepackJs = Join-Path $nodeHome 'node_modules\corepack\dist\corepack.js'
            $enableArgs = @('enable', '--install-directory', $nodeHome) + $shims
            $label = 'corepack enable ' + ($shims -join ' ')
            if (-not (Test-Path -LiteralPath $corepackJs -PathType Leaf)) {
                $status = 'Skipped'; $message = "同期先の Node.js に corepack が同梱されていません（$label は行いません）"
            } elseif ($PSCmdlet.ShouldProcess("v$toVer", $label)) {
                try {
                    $r = Invoke-CorepackExe -NodeHome $nodeHome -Arguments $enableArgs
                    if ($r.ExitCode -eq 0) { $status = 'Installed'; $message = $label }
                    else { $status = 'Failed'; $message = "終了コード $($r.ExitCode)" }
                } catch {
                    $status = 'Failed'; $message = $_.Exception.Message
                }
            } else {
                $status = 'WhatIf'; $message = $label
            }
            $obj = New-NvmSyncResult -Kind 'Corepack' -Name 'corepack' -Status $status -Message $message
            $results.Add($obj)
            $obj
        }
    }

    if ($SyncNpmVersion) {
        $readNpmVersion = {
            param($versionDir)
            $json = Join-Path $versionDir 'node_modules\npm\package.json'
            if (-not (Test-Path -LiteralPath $json -PathType Leaf)) { return $null }
            try {
                $pkg = Get-Content -LiteralPath $json -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($pkg.PSObject.Properties.Name -contains 'version') { return [string]$pkg.version }
            } catch { }
            $null
        }
        $oldNpm = & $readNpmVersion (Join-Path $Root "v$fromVer")
        $newNpm = & $readNpmVersion $nodeHome
        $status = $null
        $message = ''
        $shown = if ($oldNpm) { $oldNpm } else { '' }
        if (-not $oldNpm) {
            $status = 'Failed'; $message = "同期元の npm のバージョンを読めません（node_modules\npm\package.json）"
        } elseif ($oldNpm -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?\z') {
            $status = 'Failed'; $message = '同期元の npm のバージョンの形式が不正です'; $shown = ''
        } elseif ($oldNpm -eq $newNpm) {
            $status = 'Skipped'; $message = "同期先の npm は既に $oldNpm です"
        } else {
            $spec = "npm@$oldNpm"
            if ($PSCmdlet.ShouldProcess("v$toVer", "npm install -g $spec")) {
                try {
                    $r = Invoke-NpmExe -NodeHome $nodeHome -Arguments @('install', '-g', $spec)
                    if ($r.ExitCode -eq 0) { $status = 'Installed'; $message = $spec }
                    else { $status = 'Failed'; $message = "終了コード $($r.ExitCode)" }
                } catch {
                    $status = 'Failed'; $message = $_.Exception.Message
                }
            } else {
                $status = 'WhatIf'; $message = "npm install -g $spec"
            }
        }
        $obj = New-NvmSyncResult -Kind 'NpmVersion' -Name 'npm' -Version $shown -Status $status -Message $message
        $results.Add($obj)
        $obj
    }

    $count = { param($st) @($results | Where-Object { $_.Status -eq $st }).Count }
    $failed = & $count 'Failed'
    $pkgFailed = @($results | Where-Object { $_.Status -eq 'Failed' -and $_.Kind -eq 'Package' }).Count
    Write-Information ("同期結果 v{0} -> v{1}: Installed {2} / Skipped {3} / Excluded {4} / Failed {5} / WhatIf {6}" -f `
            $fromVer, $toVer, (& $count 'Installed'), (& $count 'Skipped'), (& $count 'Excluded'), $failed, (& $count 'WhatIf')) -InformationAction Continue
    if ($pkgFailed -gt 0) { Write-Error "$pkgFailed 件のパッケージの同期に失敗しました。" }
    if ($failed -gt $pkgFailed) { Write-Error "$($failed - $pkgFailed) 件の設定の同期に失敗しました。" }
}

function Invoke-NvmSync {
    <#
    .SYNOPSIS
        nvmsync install <ver> [-From <ver>]。nvm install 後にグローバルパッケージを同期するラッパー。
    .DESCRIPTION
        同期元（既定は nvm current の結果）を控えてから nvm install <ver> を実行し、成功時のみ Sync-NvmPackage を呼ぶ。
        nvm install が失敗したときは同期せずエラーにする。nvm use は実行しない（nvm-windows では管理者権限と UAC を伴うため）。
        <ver> は x.y.z 形式の完全なバージョンに限る（同期先を特定するため）。-WhatIf では nvm install も実行しない。
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0)][ValidateSet('install')][string]$Command,
        [Parameter(Mandatory, Position = 1)][string]$Version,
        [string]$From,
        [string[]]$Exclude = @(),
        [switch]$PreserveVersion,
        [switch]$SkipNpmrc,
        [switch]$SkipCorepack,
        [switch]$SyncNpmVersion,
        [string]$Root
    )

    $toVer = ConvertTo-NvmVersion -Version $Version

    if ([string]::IsNullOrWhiteSpace($From)) {
        $cur = Invoke-NvmExe -Arguments @('current')
        $fromVer = $null
        if ($cur.ExitCode -eq 0) {
            foreach ($line in $cur.Output) { if ("$line" -match '(\d+\.\d+\.\d+)') { $fromVer = $Matches[1]; break } }
        }
        if (-not $fromVer) { throw '同期元を判定できません（nvm current が有効なバージョンを返しませんでした）。-From で指定してください。' }
    } else {
        $fromVer = ConvertTo-NvmVersion -Version $From
    }

    if ([string]::IsNullOrWhiteSpace($Root)) { $Root = Get-NvmRoot }

    if ($PSCmdlet.ShouldProcess("v$toVer", 'nvm install')) {
        $r = Invoke-NvmExe -Arguments @('install', $toVer)
        if ($r.ExitCode -ne 0) { throw "nvm install $toVer が失敗しました（終了コード $($r.ExitCode)）。同期は行いません。" }
    } elseif (-not (Test-Path -LiteralPath (Join-Path $Root "v$toVer") -PathType Container)) {
        Write-Information "v$toVer は未インストールのため、-WhatIf では同期の確認を省略します。" -InformationAction Continue
        return
    }

    Sync-NvmPackage -From $fromVer -To $toVer -Exclude $Exclude -PreserveVersion:$PreserveVersion -SkipNpmrc:$SkipNpmrc -SkipCorepack:$SkipCorepack -SyncNpmVersion:$SyncNpmVersion -Root $Root -WhatIf:$WhatIfPreference
}

Set-Alias -Name nvmsync -Value Invoke-NvmSync

Export-ModuleMember -Function 'Get-NvmRoot', 'Get-NvmGlobalPackage', 'Sync-NvmPackage', 'Invoke-NvmSync' -Alias 'nvmsync'
