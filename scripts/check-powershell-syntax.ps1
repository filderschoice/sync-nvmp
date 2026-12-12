# PowerShell ファイル（src・tests・scripts 配下の ps1/psm1/psd1）をパーサーで構文検査する。エラーがあれば終了コード1。
# -Root はテスト用（既定はリポジトリのルート）。
param([string]$Root = (Join-Path $PSScriptRoot '..'))

$failed = 0
$files = @(Get-ChildItem -Path (Join-Path $Root 'src'), (Join-Path $Root 'tests'), (Join-Path $Root 'scripts') -Recurse -Include *.ps1, *.psm1, *.psd1 -ErrorAction SilentlyContinue)
if ($files.Count -eq 0) {
    Write-Host '構文検査: 対象ファイルが0件です（パスの誤りの可能性）。'
    exit 1
}
foreach ($f in $files) {
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    foreach ($e in $errors) { $failed++; Write-Host "$($f.FullName):$($e.Extent.StartLineNumber): $($e.Message)" }
}
Write-Host "構文検査: $($files.Count) ファイル、エラー $failed 件"
exit $(if ($failed -gt 0) { 1 } else { 0 })
