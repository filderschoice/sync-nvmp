<!-- markdownlint-disable-file MD041 -->
<!-- AIエージェント専用設計記録ファイル（ユーザ編集禁止） -->
<!-- このファイルはAIエージェントがプロンプト指示の処理実行時のみ自動更新します。 -->
<!-- schema: records.design.v1 -->

<!-- COPILOT_RECORDS:BEGIN -->

# 実装用プロンプト設計書

## 目的

- nvm-windows で `nvm install` により別バージョンの Node.js へ切り替えたとき、元のバージョンへ入れていた
  グローバル npm パッケージを新バージョンへ同期するツールを、同一要件で再実装できるようにする。

## 対象システム概要

- 対象: PowerShell モジュール `NvmPackageSync`（`src/NvmPackageSync/`）。ユーザー決定は「nvm-windows」「PowerShell モジュール」。
- 前提環境: Windows PowerShell 5.1 互換、nvm-windows（実機検証は 1.2.2）、テストは Pester 3.4（`Should Be` 記法）。
- nvm-windows には install 後フックが無いため、ラッパーコマンド `nvmsync`（関数 `Invoke-NvmSync` のエイリアス）方式とする。

## 実装済み機能要件

- R-01 nvm ルートの解決（実装済み）: `Get-NvmRoot` は環境変数 `NVM_HOME` を優先し（末尾の区切りは除去）、
  無ければ `nvm root` の出力を解析する（`Current Root: <path>` 形式またはパスのみの行）。解析不能・非0終了はエラー。
- R-02 外部コマンドの集約（実装済み BL-011）: `Invoke-NvmExe -Arguments`・`Invoke-NpmExe -NodeHome -Arguments`・
  `Invoke-CorepackExe -NodeHome -Arguments` が外部プロセス起動の唯一の入口で、
  戻り値は `[pscustomobject]@{ ExitCode; Output }`。`Invoke-NpmExe` は
  `<NodeHome>\node.exe` と `<NodeHome>\node_modules\npm\bin\npm-cli.js` を直接起動し、`nvm use` を要さない。
  `Invoke-CorepackExe` は同じ形で `<NodeHome>\node_modules\corepack\dist\corepack.js` を起動する（無ければ例外）。
  3関数は内部関数（非公開）で、テストは `InModuleScope` 内で `Mock` する。呼び出し元が
  `$ErrorActionPreference = 'Stop'` でも native の stderr で終了エラー化しないよう、関数内で `Continue` にして終了コードで判定する
  （`Invoke-NvmExe` は偽の nvm.cmd でテスト済み。2026-12-13 の実機確認（BL-013）で、`Invoke-NvmExe` の `nvm install`、`Invoke-NpmExe` の
  `npm install -g` と `npm@<ver>` の実行、`Invoke-CorepackExe` の `corepack enable` が実プロセスとして動作した。
  同日の BL-008 の実機確認で、`nvmsync install 22.24.0 -From 24.18.0 -SkipNpmrc -SkipCorepack` により
  パッケージ（@anthropic-ai/claude-code）が新版へ再インストールされ、存在しない名前のダミーパッケージ（package.json のみ）を旧版へ置いても
  そのダミーは Failed（終了コード1）、claude-code は Installed となり同期が継続し、要約に Failed 1 が出ることを確認した。
  ダミーが名前順で先頭になる場合（スコープ付きの名前）でも同期は継続し、最後に失敗件数のエラーを出して終了した。
  逆方向の同期（旧版が新版より新しい場合）は、ユーザーが「逆方向の同期はないので完了としてよい」と判断したため確認対象外）。
- R-03 一覧取得（実装済み）: `Get-NvmGlobalPackage -Version <ver> [-Root]` は `v<ver>\node_modules` を走査し、
  `Name`・`Version`・`IsLink`・`Path` を返す。`@scope` 配下は `@scope/name`、`.` 始まりのディレクトリは除外、
  package.json が無い・読めないものは警告して除く。ジャンクション・シンボリックリンク（ReparsePoint）は
  `IsLink = $true` で返し同期対象にしない。バージョンは先頭の `v` 付きでも可。未インストールのバージョンはエラー、
  node_modules が無ければ空。バージョン文字列は内部関数 `ConvertTo-NvmVersion` で `x.y.z`（先頭の `v` は可）に限り、
  パス組み立てへの逸脱を防ぐ（`Sync-NvmPackage`・`Invoke-NvmSync` の From・To も同じ検証）。
- R-04 同期（実装済み BL-004・BL-005・BL-010〜BL-012）:
  `Sync-NvmPackage -From -To [-Exclude] [-PreserveVersion] [-SkipNpmrc] [-SkipCorepack] [-SyncNpmVersion] [-Root]`
  （SupportsShouldProcess）は、同期元の全パッケージを走査し、パッケージごとに結果オブジェクト
  （`Name`・`Version`・`Status`・`Message`・`Kind`）をパイプラインへ出力する。`Kind` は結果の種類で、パッケージは `Package`、
  npmrc は `Npmrc`（結果オブジェクトは内部関数 `New-NvmSyncResult` で作る）。`Status` は次のとおり。
  `Excluded`（除外対象。既定 `npm` と `corepack`、`-Exclude` で追加。比較は大文字小文字を区別しない）、
  `Skipped`（リンク、または同期先に同名が導入済み）、`Installed`、`Failed`（npm の非0終了または起動の例外。
  `Message` に理由）、`WhatIf`（`-WhatIf` で npm を呼ばない場合）。
  インストールは `Invoke-NpmExe` で `install -g <spec>`。`<spec>` は既定がパッケージ名のみ（最新版）、
  `-PreserveVersion` で `name@version`。名前が `-` で始まるものは npm のオプションと解釈されるため
  `Failed`（理由つき）にして install しない。1件の失敗で止めず残りを処理する。
  最後に件数の要約（Installed・Skipped・Excluded・Failed・WhatIf）を `Write-Information`
  （`-InformationAction Continue` で表示）で出し、Failed が1件以上なら `Write-Error`（非終了）で知らせる。
  From と To が同じ、またはどちらかが未インストールならエラー（先頭の `v` は除去して比較）。
  グローバル npmrc のコピー（BL-010）: パッケージの処理の後、同期元の `<nvmRoot>\v<ver>\etc\npmrc` があれば同期先の同じ位置へ
  コピーする（`etc` が無ければ作る）。結果は `Kind = Npmrc`・`Name = npmrc` で、`Installed`（コピー）、`Skipped`（同期先に既存の
  npmrc があり上書きしない）、`WhatIf`、`Failed`（コピーの例外。`Message` はパスを含む例外メッセージのみ）。同期元に無ければ結果を出さない。
  `-SkipNpmrc` で無効化する。npmrc は認証情報を含み得るため、内容を読まず・表示せずにファイル単位でコピーする。
  件数の要約は Kind を問わず `Status` で数える。`Failed` の `Write-Error` はパッケージの失敗（`N 件のパッケージの同期に失敗しました。`）と
  パッケージ以外の失敗（`N 件の設定の同期に失敗しました。`）を別に出す。
  corepack enable の再適用（BL-011）: npmrc の後に実行する。同期元の直下に `yarn.cmd`・`pnpm.cmd` があり、かつ同期元の
  node_modules に同名のグローバルパッケージが無い（npm で入れたものではない）ものを corepack 由来とみなし、検出した名前だけを
  `Invoke-CorepackExe` で `enable --install-directory <同期先ディレクトリ> <名前...>` として起動する（書き込み先を同期先に限り、
  管理者権限を要さない）。結果は `Kind = Corepack`・`Name = corepack` で、`Installed`、`WhatIf`、`Skipped`（同期先に
  corepack.js が無い。Node.js v25 以降は同梱されないため失敗にしない）、`Failed`（非0終了・例外）。シムが無ければ結果を出さない。
  `-SkipCorepack` で無効化する。
  npm 自体のバージョン追従（BL-012）: 既定は無効で、`-SyncNpmVersion` 指定時のみ最後に実行する（npm の入れ替えに失敗しても
  同梱の npm によるパッケージ同期を先に終えるため）。同期元の `v<ver>\node_modules\npm\package.json` の `version` を読み、
  同期先の npm と異なれば `Invoke-NpmExe` で `install -g npm@<同期元のバージョン>` を引数配列で実行する。結果は
  `Kind = NpmVersion`・`Name = npm`・`Version = 同期元の npm のバージョン` で、`Installed`、`Skipped`（同一バージョン）、`WhatIf`、
  `Failed`（非0終了・例外・同期元の version が読めない・形式不正）。バージョンは `x.y.z`（`-beta.1` などの接尾辞は可）に限って検証する。
  同期元の npm が同期先に同梱のものより古くても指定どおり入れる（明示指定のときだけ動くため）。
- R-05 ラッパー（実装済み BL-006）: `Invoke-NvmSync`（エイリアス `nvmsync`）は
  `nvmsync install <ver> [-From <ver>] [-Exclude] [-PreserveVersion] [-SkipNpmrc] [-SkipCorepack] [-SyncNpmVersion]
  [-Root] [-WhatIf]`。
  `<ver>` は `x.y.z` 形式（先頭の `v` は可）に限る（同期先を特定するため。`lts` などはエラー）。同期元の既定は `nvm current` の出力から
  抽出したバージョンで、判定できなければ `-From` を求めてエラー。`nvm install <ver>` が非0なら例外を投げ同期しない。
  成功時のみ `Sync-NvmPackage -From -To -Exclude -PreserveVersion -SkipNpmrc -SkipCorepack -SyncNpmVersion -WhatIf`
  を呼ぶ。`-WhatIf` では `nvm install` を実行せず、同期先が導入済みなら `-WhatIf` 付きで同期の予定を表示し、未導入なら同期の確認を省略する。
  `nvm use` は実行しない（nvm-windows では管理者権限と UAC を伴うため）。
- R-06 インストール・アンインストール（実装済み BL-015・BL-016）: `scripts\install.ps1`（SupportsShouldProcess）は
  モジュール（`src\NvmPackageSync`）を利用者単位の PSModulePath 配下へ配置し、`Import-Module` なしで `nvmsync` が自動読み込み
  されるようにする。管理者権限は不要。配置先は `[Environment]::GetFolderPath('MyDocuments')` 配下の
  `WindowsPowerShell\Modules\NvmPackageSync`（`pwsh` がある、または `PowerShell\Modules` が既にあるときは
  `PowerShell\Modules\NvmPackageSync` も）。既定は `New-Item -ItemType Junction` によるリポジトリへのジャンクション、`-Copy` でコピー。
  既存は上書きせず `Skipped`（警告）、`-Force` で置き換える（実ディレクトリは `NvmPackageSync.psd1` を含む場合だけ。含まなければ
  `Skipped`。旧版は同じ Modules 配下の `.NvmPackageSync.bak-<guid>` へ退避してから配置し、成功後に退避を削除、失敗時は戻す。
  戻せなければ退避先の完全パスを警告して元の例外を再送出し、退避の削除に失敗したら警告して続行する（`Message` に残った旨を入れる）。
  通常ファイルが既存の場合も `Skipped`。リンク先に psd1 があるジャンクションの置換はリンクだけが差し替わりリンク先は残る。
  既知の制約として、包含判定は文字列比較で、8.3 短縮名・`\\?\`・ジャンクション経由の実体同一性までは見ない。復元失敗・退避削除失敗の経路は
  排他ロックでは再現できず自動テストが無い（未検証）。
  ジャンクションは `Directory.Delete(path, $false)` でリンクだけを削除しリンク先を消さない）。`-WhatIf` では何も変更しない。
  `-ModulesRoot`（配置先を1か所へ差し替え。テスト用。最初に `$PSCmdlet.GetUnresolvedProviderPathFromPSPath` で絶対パス化し、
  .NET のカレントディレクトリ基準とのずれを防ぐ）と `-SourcePath`（モジュールの元の差し替え。テスト用）を持つ。
  `-SourcePath` の既定値は param ではなく本体で `$PSScriptRoot`（空なら `$MyInvocation.MyCommand.Path` の親）から解決する
  （5.1 の `powershell -File` では param の既定値の評価時に `$PSScriptRoot` が空になるため。BL-021）。
  モジュールの元に `NvmPackageSync.psd1` が無ければエラー。配置先がモジュールの元と同一または包含関係ならエラー。結果は
  `Path`・`Mode`・`Status`（`Installed`・`Replaced`・`Skipped`・`WhatIf`）・`Message` を出力する。
  入手元の印の扱い（BL-030）: ブロックを解除していない zip から `-Copy` すると `Zone.Identifier` が配置先に残り、実行ポリシー
  RemoteSigned で `psm1` を読み込めない。各配置先の処理後に `NvmPackageSync.psd1`・`.psm1` だけを調べ（`-WhatIf` などで
  配置しない場合は元、それ以外は導入済みの `Skipped` を含め配置先。psd1 の無いディレクトリは対象外）、ZoneId が 3 以上なら
  `Unblock-File` の解除コマンド（単一引用符はエスケープ）を警告し `Message` にも入れる。利用者の知らないうちに印を外さないため、
  解除は `-Unblock` 指定時だけ行い、`-WhatIf` では変更しない。ジャンクションではリンク先のファイルが書き換わる旨を示す。
  解除は再確認せず実行して印を調べ直し、結果どおりに表示する（リンク先を書き換えた場合は成功でも警告する）。解除の失敗は警告にとどめる。実行ポリシーと他のファイルは変更しない。モジュールは未署名のため AllSigned は対象外。
  一時ディレクトリと pwsh の RemoteSigned で再現と解消を確認した。実際のダウンロード zip での `-Unblock` は未確認。
  `scripts\uninstall.ps1`（SupportsShouldProcess、`-ModulesRoot`）は `WindowsPowerShell\Modules` と `PowerShell\Modules` の両方を
  常に走査して取り除く。ジャンクションはリンクだけを削除し、
  実ディレクトリは `NvmPackageSync.psd1` を含む場合だけ削除する（含まなければ `Skipped`）。無ければ `NotFound`、他のモジュールは触らない。
  結果は `Path`・`Status`（`Removed`・`NotFound`・`Skipped`・`WhatIf`）・`Message`。モジュール本体（`src`）は変更しない。
  実機の PSModulePath への配置の確認（BL-017）。2026-12-13 に PowerShell 7.7.1 と 5.1 で、自動読み込み・非上書き・
  ドライラン・解除（リポジトリ側が残ること）・配置先の解決と、実際の `-Force` の置き換え（ジャンクション→ジャンクション、
  →コピー→ジャンクション。置き換え時の `Status` は `Replaced`）を確認済み。実際の `git pull` の反映、
  復元失敗・退避削除失敗の警告表示、リダイレクトされた MyDocuments は未確認（ユーザーが実機で気づいたときに起票する。
  ユーザー判断により BACKLOG の管理対象から外した）。

## 設計方針

- 1ファイルのモジュール（`NvmPackageSync.psm1`）。公開関数は `FunctionsToExport` と `Export-ModuleMember` の双方で絞る。
  マニフェスト（`NvmPackageSync.psd1`）は公開用のメタデータを持つ（Author `filderschoice`、Copyright `(c) 2026 filderschoice`、
  `PrivateData.PSData` の Tags・LicenseUri・ProjectUri。`ModuleVersion` は 0.1.1）。ライセンスは MIT（リポジトリ直下の `LICENSE`）。
  PowerShell Gallery への公開は行わない。`Test-ModuleManifest` の成功と上記の値は単体テストで検証する。
- 一覧取得は `npm ls -g` ではなくディレクトリ走査（非アクティブなバージョンでも npm 無しで読める）。
- 既定を最新版の再インストールにするのは Unix 版 nvm の `reinstall-packages` と同じ挙動で、メジャー更新時の非互換を避けるため。

## 非機能要件

- 性能: 同期先の npm を直接起動する以外に不要なプロセス起動をしない。
- 信頼性: 1パッケージの失敗で全体を止めない。From と To の検証（同一・未インストールはエラー）を先に行う。
- セキュリティ/プライバシー: 資格情報を扱わない。外部通信は `npm install -g` のレジストリ接続のみ。
  ユーザー入力（パッケージ名・バージョン）は引数配列で渡し、文字列連結でコマンドを組み立てない。

## 実装制約

- 文字コード: PowerShell 5.1 は BOM 無し UTF-8 を ANSI と解釈するため、日本語を含む `.ps1`/`.psm1`/`.psd1` は UTF-8 BOM 付きで保存する。
- テスト: Pester 3.4 では `InModuleScope` に引数を渡せないためグローバル変数経由で渡し、Mock の呼び出し回数は
  Context 単位で数えられるため、回数を検証する It は Context ごとに分ける。
  実環境の nvm・npm・ネットワークを使わない。ファイル系は `TestDrive`、外部起動は Mock。
  実行は `Invoke-Pester -Path tests -EnableExit`。
- 品質ゲートの PowerShell 向け定義は確定済み（CLAUDE.md の品質ゲート定義）。構文検査（`scripts/check-powershell-syntax.ps1`。
  対象ファイルが0件または構文エラーがあれば終了コード1）、Pester 3.4、脆弱性チェックは依存が無いため対象外。
- 実機確認は BL-017・BL-013・BL-008 を 2026-12-13 に実施済み（BL-008 の逆方向の同期はユーザー判断により対象外。
  BL-017 の未確認の3項目は上記のとおり管理対象外）。インストール関連のテストは `-ModulesRoot` で一時ディレクトリへ向け、
  実環境の Modules や `$PROFILE` を触らない。

## エージェント実装指示

- 初回実装時: 構成、セットアップ（`scripts\install.ps1`、または `Import-Module .\src\NvmPackageSync\NvmPackageSync.psd1`）、テスト実行手順を示す。
- 追加実装時: 変更ファイル一覧、追加テスト、互換性影響を示し、未記載の要件は既存仕様を維持する。
- トレーサビリティ: 要件 R-xx を BACKLOG の id と対応させ、実装済みの項目だけを「実装済み」と書く。

<!-- COPILOT_RECORDS:END -->
