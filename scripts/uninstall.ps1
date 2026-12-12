# install.ps1 が利用者単位の Modules 配下へ配置した NvmPackageSync（ジャンクションまたはコピー）を取り除く。
# ジャンクションはリンクだけを削除し、リンク先（リポジトリ側）のファイルは消さない。管理者権限は不要。
# 実ディレクトリは NvmPackageSync.psd1 を含む場合だけ削除する（無関係なディレクトリを消さないため）。
# -WhatIf で何も変更せず予定だけを表示する。-ModulesRoot は Modules ディレクトリの差し替え用（install.ps1 と同じ）。
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ModulesRoot
)

$ErrorActionPreference = 'Stop'
$moduleName = 'NvmPackageSync'

if ($ModulesRoot) {
    # .NET の API は PowerShell の現在の場所を基準にしないため、最初に絶対パスへ解決する
    $roots = @($PSCmdlet.GetUnresolvedProviderPathFromPSPath($ModulesRoot))
} else {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    $roots = @((Join-Path $docs 'WindowsPowerShell\Modules'), (Join-Path $docs 'PowerShell\Modules'))
}

foreach ($root in $roots) {
    $dest = Join-Path $root $moduleName
    $status = 'Removed'
    $message = ''
    $existing = Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
    if (-not $existing) {
        $status = 'NotFound'
    } else {
        $isLink = [bool]($existing.Attributes -band [IO.FileAttributes]::ReparsePoint)
        if (-not $isLink -and -not (Test-Path -LiteralPath (Join-Path $dest "$moduleName.psd1") -PathType Leaf)) {
            $status = 'Skipped'
            $message = "$moduleName.psd1 が無いディレクトリのため削除しません。"
            Write-Warning "$dest : $message"
        } elseif (-not $PSCmdlet.ShouldProcess($dest, '取り除く')) {
            $status = 'WhatIf'
        } elseif ($isLink) {
            [System.IO.Directory]::Delete($dest, $false)
        } else {
            Remove-Item -LiteralPath $dest -Recurse -Force
        }
    }
    [pscustomobject]@{ Path = $dest; Status = $status; Message = $message }
}
