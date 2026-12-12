Set-StrictMode -Version 2.0

# 外部コマンド呼び出しはこの2関数へ集約する（テストでは Mock で差し替える）。
# 戻り値は [pscustomobject]@{ ExitCode = <int>; Output = <string[]> }。

function Invoke-NvmExe {
    [CmdletBinding()]
    param([string[]]$Arguments = @())

    $cmd = Get-Command -Name 'nvm' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) { throw 'nvm コマンドが見つかりません。nvm-windows をインストールし PATH を確認してください。' }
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
    $out = & $node $npmCli @Arguments 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($out) }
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

Export-ModuleMember -Function 'Get-NvmRoot'
