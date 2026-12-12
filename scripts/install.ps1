# NvmPackageSync を利用者単位の PSModulePath 配下へ配置し、Import-Module なしで nvmsync を自動読み込みできるようにする。
# 管理者権限は不要。既定はリポジトリ（src\NvmPackageSync）へのジャンクション（git pull の更新が反映される）、-Copy でコピー。
# 既存のインストールは上書きせず警告する（-Force で置き換える）。-WhatIf で何も変更せず予定だけを表示する。
# -ModulesRoot は配置先の Modules ディレクトリの差し替え用（テスト・特殊な環境向け。指定時は1か所だけに配置する）。
# -SourcePath はモジュールのディレクトリの差し替え用（テスト用。既定はこのスクリプトの隣の src\NvmPackageSync）。
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ModulesRoot,
    [switch]$Copy,
    [switch]$Force,
    [string]$SourcePath = (Join-Path $PSScriptRoot '..\src\NvmPackageSync')
)

$ErrorActionPreference = 'Stop'
$moduleName = 'NvmPackageSync'

if (-not (Test-Path -LiteralPath (Join-Path $SourcePath "$moduleName.psd1") -PathType Leaf)) {
    throw "モジュールが見つかりません: $SourcePath（$moduleName.psd1 がありません）"
}
$source = (Resolve-Path -LiteralPath $SourcePath).Path

if ($ModulesRoot) {
    $roots = @($ModulesRoot)
} else {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    $roots = @(Join-Path $docs 'WindowsPowerShell\Modules')
    $ps7Root = Join-Path $docs 'PowerShell\Modules'
    if ((Get-Command pwsh -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $ps7Root)) { $roots += $ps7Root }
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
    } elseif (-not $PSCmdlet.ShouldProcess($dest, "$mode で $source を配置")) {
        $status = 'WhatIf'
    } else {
        if ($existing) {
            if ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                # ジャンクションはリンクだけを削除する（リンク先の内容は消さない）
                [System.IO.Directory]::Delete($dest, $false)
            } else {
                Remove-Item -LiteralPath $dest -Recurse -Force
            }
            $status = 'Replaced'
        }
        if (-not (Test-Path -LiteralPath $root)) { New-Item -ItemType Directory -Path $root -Force | Out-Null }
        if ($Copy) {
            Copy-Item -LiteralPath $source -Destination $dest -Recurse
        } else {
            New-Item -ItemType Junction -Path $dest -Target $source | Out-Null
        }
    }
    [pscustomobject]@{ Path = $dest; Mode = $mode; Status = $status; Message = $message }
}
