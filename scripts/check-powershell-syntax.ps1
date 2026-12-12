# PowerShell ファイル（src と tests 配下の ps1/psm1/psd1）をパーサーで構文検査する。エラーがあれば終了コード1。
$failed = 0
$files = Get-ChildItem -Path (Join-Path $PSScriptRoot '..\src'), (Join-Path $PSScriptRoot '..\tests') -Recurse -Include *.ps1, *.psm1, *.psd1
foreach ($f in $files) {
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    foreach ($e in $errors) { $failed++; Write-Host "$($f.FullName):$($e.Extent.StartLineNumber): $($e.Message)" }
}
Write-Host "構文検査: $($files.Count) ファイル、エラー $failed 件"
exit $(if ($failed -gt 0) { 1 } else { 0 })
