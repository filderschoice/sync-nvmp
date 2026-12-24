# NvmPackageSync を利用者単位の PSModulePath 配下へ配置し、Import-Module なしで nvmsync を自動読み込みできるようにする。
# 管理者権限は不要。既定はリポジトリ（src\NvmPackageSync）へのジャンクション（git pull の更新が反映される）、-Copy でコピー。
# 既存のインストールは上書きせず警告する（-Force で置き換える）。-WhatIf で何も変更せず予定だけを表示する。
# -ModulesRoot は配置先の Modules ディレクトリの差し替え用（テスト・特殊な環境向け。指定時は1か所だけに配置する）。
# -SourcePath はモジュールのディレクトリの差し替え用（テスト用。既定はこのスクリプトの隣の src\NvmPackageSync）。
# モジュールのファイル（psd1・psm1）にインターネットから入手した印（Zone.Identifier の ZoneId が 3 以上）があると、
# 実行ポリシー RemoteSigned などで読み込めないため警告する。-Unblock を指定したときだけ、配置先のそれらのファイルの
# 印を外す（ジャンクション配置ではリンク先＝展開元のファイルが書き換わる）。実行ポリシーや他のファイルは変更しない。
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ModulesRoot,
    [switch]$Copy,
    [switch]$Force,
    [switch]$Unblock,
    [string]$SourcePath
)

$ErrorActionPreference = 'Stop'
$moduleName = 'NvmPackageSync'

# 既定値は param ブロックではなくここで解決する。Windows PowerShell 5.1 の `powershell -File` では、
# param の既定値の評価時点で $PSScriptRoot が空になり Join-Path が失敗するため。
if ([string]::IsNullOrWhiteSpace($SourcePath)) {
    $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
    $SourcePath = Join-Path $scriptDir '..\src\NvmPackageSync'
}

if (-not (Test-Path -LiteralPath (Join-Path $SourcePath "$moduleName.psd1") -PathType Leaf)) {
    throw "モジュールが見つかりません: $SourcePath（$moduleName.psd1 がありません）"
}
$source = (Resolve-Path -LiteralPath $SourcePath).Path

if ($ModulesRoot) {
    # .NET の API は PowerShell の現在の場所を基準にしないため、最初に絶対パスへ解決して以降はそれだけを使う
    $roots = @($PSCmdlet.GetUnresolvedProviderPathFromPSPath($ModulesRoot))
} else {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    $roots = @(Join-Path $docs 'WindowsPowerShell\Modules')
    $ps7Root = Join-Path $docs 'PowerShell\Modules'
    if ((Get-Command pwsh -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $ps7Root)) { $roots += $ps7Root }
}

function Test-IsLink($item) { [bool]($item.Attributes -band [IO.FileAttributes]::ReparsePoint) }
function Remove-Entry($path) {
    $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if (-not $item) { return }
    if (Test-IsLink $item) {
        # ジャンクションはリンクだけを削除する（リンク先の内容は消さない）
        [System.IO.Directory]::Delete($path, $false)
    } else {
        Remove-Item -LiteralPath $path -Recurse -Force
    }
}

# 指定したディレクトリのモジュールのファイルのうち、インターネットから入手した印が付いたもののパスを返す
function Get-BlockedFile($directory) {
    foreach ($name in "$moduleName.psd1", "$moduleName.psm1") {
        $path = Join-Path $directory $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { continue }
        # 印（代替データストリーム）が無いファイルや、ストリーム非対応のファイルシステムではエラーになるため無視する
        $zone = @()
        try { $zone = @(Get-Content -LiteralPath $path -Stream Zone.Identifier -ErrorAction SilentlyContinue) } catch { $zone = @() }
        if ($zone -match '^\s*ZoneId\s*=\s*0*([3-9]|[1-9]\d+)\s*$') { $path }
    }
}

# 配置先と元が同一または包含関係だと、置き換えで元のモジュール自体を消しかねないため先に拒否する
$srcNorm = $source.TrimEnd('\')
foreach ($root in $roots) {
    $dstNorm = (Join-Path $root $moduleName).TrimEnd('\')
    if ($srcNorm -ieq $dstNorm -or $srcNorm.StartsWith("$dstNorm\", [StringComparison]::OrdinalIgnoreCase) -or
        $dstNorm.StartsWith("$srcNorm\", [StringComparison]::OrdinalIgnoreCase)) {
        throw "配置先 $dstNorm とモジュールの元 $srcNorm が同一または包含関係です。"
    }
}

$mode = if ($Copy) { 'Copy' } else { 'Junction' }
foreach ($root in $roots) {
    $dest = Join-Path $root $moduleName
    $status = 'Installed'
    $message = ''
    $existing = Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
    if ($existing -and -not $Force) {
        $status = 'Skipped'
        $message = '既にインストールされているため変更しません（置き換えるには -Force を指定してください）。'
        Write-Warning "$dest : $message"
    } elseif ($existing -and -not (Test-IsLink $existing) -and
        -not (Test-Path -LiteralPath (Join-Path $dest "$moduleName.psd1") -PathType Leaf)) {
        $status = 'Skipped'
        $message = "$moduleName.psd1 が無いディレクトリのため置き換えません。"
        Write-Warning "$dest : $message"
    } elseif (-not $PSCmdlet.ShouldProcess($dest, "$mode で $source を配置")) {
        $status = 'WhatIf'
    } else {
        if (-not (Test-Path -LiteralPath $root)) { New-Item -ItemType Directory -Path $root -Force | Out-Null }
        $backup = $null
        if ($existing) {
            # 旧版は削除せず退避し、配置に成功してから消す（失敗時は戻す）
            $backup = Join-Path $root ".$moduleName.bak-$([guid]::NewGuid().ToString('N'))"
            [System.IO.Directory]::Move($dest, $backup)
            $status = 'Replaced'
        }
        try {
            if ($Copy) {
                Copy-Item -LiteralPath $source -Destination $dest -Recurse
            } else {
                New-Item -ItemType Junction -Path $dest -Target $source | Out-Null
            }
        } catch {
            if ($backup) {
                try {
                    Remove-Entry $dest
                    [System.IO.Directory]::Move($backup, $dest)
                } catch {
                    Write-Warning "旧版を元へ戻せませんでした。旧版は退避先に残っています: $backup （理由: $($_.Exception.Message)）"
                }
            }
            throw
        }
        if ($backup) {
            try {
                Remove-Entry $backup
            } catch {
                $message = "配置は成功しましたが、旧版の退避を削除できませんでした: $backup"
                Write-Warning "$message （理由: $($_.Exception.Message)）"
            }
        }
    }

    # 配置しなかった場合（-WhatIf など）は、これから配置する元のファイルを調べるだけにする
    $checkDir = if ($status -eq 'WhatIf') { $source } else { $dest }
    # psd1 の無いディレクトリや通常ファイルは、このモジュールではないため調べない
    $blocked = @()
    if (Test-Path -LiteralPath (Join-Path $checkDir "$moduleName.psd1") -PathType Leaf) {
        $blocked = @(Get-BlockedFile $checkDir)
    }
    if ($blocked.Count -gt 0) {
        $found = 'インターネットから入手した印（Zone.Identifier）が付いたファイルがあり、実行ポリシーによっては読み込めません'
        if ($status -eq 'WhatIf') { $found = "配置元（展開元）$source に、$found" }
        $item = Get-Item -LiteralPath $checkDir -Force
        $linkTarget = if (Test-IsLink $item) { "$($item.Target)" } else { $null }
        $linkNote = if ($linkTarget) { "（ジャンクションのため、解除するとリンク先 $linkTarget のファイルが書き換わります）" } else { '' }
        $quoted = @($blocked | ForEach-Object {
            "'" + [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($_) + "'"
        }) -join ', '
        $command = "Unblock-File -LiteralPath $quoted"
        $warn = $true
        if ($Unblock -and $status -ne 'WhatIf' -and $PSCmdlet.ShouldProcess(($blocked -join ', '), "印を解除（Unblock-File）$linkNote")) {
            try {
                # ShouldProcess で確認済みのため、ここでは再確認しない
                $blocked | ForEach-Object { Unblock-File -LiteralPath $_ -Confirm:$false }
                $remaining = @(Get-BlockedFile $checkDir)
                if ($remaining.Count -gt 0) { throw "印が残っています: $($remaining -join ', ')" }
                $note = "印を解除しました: $($blocked -join ', ')"
                if ($linkTarget) { $note += "（ジャンクションのため、リンク先 $linkTarget のファイルを書き換えました）" }
                $warn = [bool]$linkTarget
            } catch {
                $note = "印を解除できませんでした（理由: $($_.Exception.Message)）$linkNote。解除コマンド: $command"
            }
        } elseif ($Unblock) {
            $note = "$found$linkNote。今回は解除していません。解除コマンド: $command"
        } else {
            $note = "$found$linkNote。-Unblock を付けて実行するか、次のコマンドで解除してください: $command"
        }
        if ($warn) { Write-Warning "$dest : $note" }
        $message = if ($message) { "$message $note" } else { $note }
    }
    [pscustomobject]@{ Path = $dest; Mode = $mode; Status = $status; Message = $message }
}
