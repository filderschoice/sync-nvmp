<!-- markdownlint-disable-file MD041 -->
<!-- AIエージェント専用実施記録ファイル（ユーザ編集禁止） -->
<!-- このファイルはAIエージェントがプロンプト指示の処理実行時のみ自動更新します。 -->
<!-- schema: records.execute.v1 -->

<!-- COPILOT_RECORDS:BEGIN -->

```yaml
- date: 2026-12-24 22:42
  summary: install.ps1 の解除結果の表示とテスト、README の手順を差分レビューに沿って修正（BL-030）
  details:
    変更内容: >-
      -Unblock は Unblock-File を再確認なし（-Confirm:$false）で呼び、解除後に印を調べ直して結果どおりに表示するようにした。
      成功時もジャンクションでリンク先を書き換えた旨を残して警告する。印の読み取りの例外は無視する。解除しない場合と
      -WhatIf の警告文を分けた。テストを4件追加し1件を拡充。README.md・README.en.md は -Copy -Unblock の例を足し、
      手動コマンドを psd1・psm1 だけに限定してジャンクションの注記を加えた
    変更ファイル:
      - scripts/install.ps1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - README.en.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
    検証コマンド: CLAUDE.md の品質ゲート定義の全ゲート
    検証結果: >-
      成功 - 構文検査エラー0、Pester 116件中116件成功、markdownlint・validate-records・scan-secrets 合格。
      -Confirm の対話で No を選ぶ経路と、代替データストリーム非対応のファイルシステムは未確認
    関連ID:
      - BL-030
- date: 2026-12-24 22:39
  summary: install.ps1 がブロックされたファイルを警告し -Unblock で解除するようにし、版を 0.1.1 へ（BL-030）
  details:
    変更内容: >-
      ブロックを解除していない zip から -Copy すると Zone.Identifier が配置先に残り、実行ポリシー RemoteSigned で psm1 を
      読み込めなかった。install.ps1 が配置後（-WhatIf では元）の psd1・psm1 の ZoneId 3 以上を検出して解除コマンドを警告し、
      -Unblock 指定時だけ解除するようにした（導入済みの Skipped でも有効。ジャンクションはリンク先が書き換わる旨を表示）。
      README.md・README.en.md へ -Unblock と対処を追記し、ModuleVersion を 0.1.1 にした。タグとリリースは作っていない
    変更ファイル:
      - scripts/install.ps1
      - tests/NvmPackageSync.Tests.ps1
      - src/NvmPackageSync/NvmPackageSync.psd1
      - README.md
      - README.en.md
      - CHANGELOG.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート。加えて TestDrive 外の一時ディレクトリで pwsh の RemoteSigned による読み込みを確認
    検証結果: >-
      成功 - 構文検査エラー0、Pester 112件中112件成功、markdownlint・validate-records・scan-secrets 合格。一時ディレクトリでは
      印ありで読み込み失敗、-Unblock・表示されたコマンド・README のコマンドの後は成功。実際のダウンロード zip と
      実環境の Documents 配下では未確認
    関連ID:
      - BL-030
- date: 2026-12-14 00:12
  summary: psd1 に公開用のメタデータを追加しマニフェストのテストを追加
  details:
    変更内容: >-
      NvmPackageSync.psd1 の Author を filderschoice へ、Copyright を (c) 2026 filderschoice として追加し、
      PrivateData.PSData へ Tags（nvm・nvm-windows・npm・node・Windows）・LicenseUri・ProjectUri を追加した。
      ModuleVersion と公開範囲（FunctionsToExport・AliasesToExport）は変更していない。UTF-8 BOM は一重のまま。
      Test-ModuleManifest の成功、版、Author・Copyright・LicenseUri・ProjectUri・Tags、公開する関数とエイリアスを確かめるテストを3件追加
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psd1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/BACKLOG.md
      - docs/records/managed/EXECUTE.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 103件中103件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-025
- date: 2026-12-13 23:59
  summary: install.ps1 が Windows PowerShell 5.1 の powershell -File で失敗する不具合を修正
  details:
    変更内容: >-
      param ブロックの既定値 (Join-Path $PSScriptRoot ...) が、5.1 の powershell -File では $PSScriptRoot が空のため
      「引数が空の文字列」で失敗していた。-SourcePath の既定値を param から外し、本体で未指定のときに $PSScriptRoot
      （空なら $MyInvocation.MyCommand.Path の親）から解決するようにした。-SourcePath の外部仕様は不変。
      uninstall.ps1 は $PSScriptRoot を使わず影響なし。check-powershell-syntax.ps1 は同じ書き方だが powershell -File で動作を確認済み
      （CmdletBinding が無い）。回帰テストとして powershell.exe -File の子プロセスで -ModulesRoot を TestDrive へ向けた
      配置（-Copy）と -WhatIf の2件を追加。実環境の Modules は変更していない
    変更ファイル:
      - scripts/install.ps1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外。README の powershell -File ... install.ps1 -WhatIf を実行
    検証結果: >-
      成功 - 構文検査エラー0、Pester 100件中100件成功、markdownlint・validate-records・scan-secrets 合格。
      README のコマンドが 5.1 で成功（-WhatIf で変更なし）
    関連ID:
      - BL-021
- date: 2026-12-13 15:30
  summary: install.ps1 の復元失敗・退避削除失敗の扱いとテストを修正
  details:
    変更内容: >-
      install.ps1 の失敗時の復元を try/catch で包み、復元に失敗したら退避先の完全パスを警告して元の例外を再送出する。
      配置成功後の退避の削除に失敗したら警告して続行し、結果の Message に残った旨を入れる。包含関係テストを同一・子孫・
      配置先が元の子孫の3構成にしてメッセージで判定、配置失敗テストは locked.txt に由来する失敗かを判定する。
      README と DESIGN.md の保証範囲の記述、通常ファイルの Skipped、ジャンクション置換時のリンク先保持、包含判定の既知の制約を追記。
      復元失敗・退避削除失敗の経路は排他ロックで再現できず未検証（BL-017 の観点に追記）
    変更ファイル:
      - scripts/install.ps1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/BACKLOG.md
      - docs/records/managed/EXECUTE.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 98件中98件成功、markdownlint・validate-records・scan-secrets 合格。
      実環境の Modules に NvmPackageSync が作られていないことを Pester の前後で確認
    関連ID:
      - BL-019
- date: 2026-12-13 14:30
  summary: install.ps1・uninstall.ps1 のレビュー指摘を修正
  details:
    変更内容: >-
      -ModulesRoot を最初に絶対パス化（GetUnresolvedProviderPathFromPSPath）して以降はそれだけを使うようにした。
      install.ps1 の -Force は実ディレクトリに NvmPackageSync.psd1 が無ければ Skipped とし、置き換えは旧版を退避してから配置して
      成功後に退避を削除（失敗時は戻す）。配置先とモジュールの元が同一・包含関係ならエラー。相対パス・-Force -WhatIf・
      ジャンクションの置き換え・失敗時の旧版保持・包含関係・uninstall の -WhatIf とリンク先サブディレクトリ保持のテストを追加。
      README と DESIGN.md R-06 を実装に合わせて修正。BL-017 の確認観点へ既定の配置先の解決を追記
    変更ファイル:
      - scripts/install.ps1
      - scripts/uninstall.ps1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/BACKLOG.md
      - docs/records/managed/EXECUTE.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査 6 ファイルでエラー0、Pester 98件中98件成功、markdownlint・validate-records・scan-secrets 合格。
      実環境の Modules は触っていない
    関連ID:
      - BL-018
- date: 2026-12-13 13:30
  summary: scripts\uninstall.ps1 を追加し、README と DESIGN.md を更新
  details:
    変更内容: >-
      scripts\uninstall.ps1（SupportsShouldProcess、-ModulesRoot）を追加。ジャンクションはリンクだけを削除、実ディレクトリは
      NvmPackageSync.psd1 を含む場合だけ削除し、無ければ NotFound、含まなければ Skipped。README の導入手順を install.ps1 推奨へ
      改め、Import-Module と $PROFILE 追記は代替手段として残した。DESIGN.md へ R-06 を追加。一時ディレクトリでのテストを追加
    変更ファイル:
      - scripts/uninstall.ps1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査 6 ファイルでエラー0、Pester 89件中89件成功、markdownlint・validate-records・scan-secrets 合格。
      実環境の Modules は触っていない（実機での確認は BL-017）
    関連ID:
      - BL-016
- date: 2026-12-13 13:00
  summary: scripts\install.ps1 を追加（モジュールを利用者単位の Modules 配下へ配置）
  details:
    変更内容: >-
      scripts\install.ps1（SupportsShouldProcess）を追加。既定は WindowsPowerShell\Modules（pwsh がある、または
      PowerShell\Modules が既にあるときは PowerShell\Modules も）の NvmPackageSync へのジャンクション、-Copy でコピー。
      既存は Skipped にして警告し、-Force で置き換える（ジャンクションはリンクだけを削除）。-ModulesRoot と -SourcePath で
      差し替え可能。構文検査の対象へ scripts 配下を追加（コマンド行は変更なし）。一時ディレクトリでのテストを追加
    変更ファイル:
      - scripts/install.ps1
      - scripts/check-powershell-syntax.ps1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査 5 ファイルでエラー0、Pester 84件中84件成功、markdownlint・validate-records・scan-secrets 合格。
      実環境の Modules は触っていない（実機での確認は BL-017）
    関連ID:
      - BL-015
- date: 2026-12-13 11:30
  summary: BL-010〜012 のレビュー指摘を修正
  details:
    変更内容: >-
      npmrc のコピーを [System.IO.File]::Copy（上書きしない）へ変更し、競合で宛先が現れた場合は Skipped とした。
      npm バージョン検証の正規表現の終端を \z にして末尾改行を拒否。New-NvmSyncResult の非公開、
      -SyncNpmVersion 無指定で npm@ を呼ばないこと、末尾改行の拒否のテストを追加し、コピー失敗のテストを
      宛先 etc がファイルの状態へ変更。README のエラー通知の記述を補足
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/EXECUTE.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 75件中75件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-014
- date: 2026-12-13 11:00
  summary: npm 自体のバージョン追従（-SyncNpmVersion）を追加
  details:
    変更内容: >-
      Sync-NvmPackage と Invoke-NvmSync にスイッチ -SyncNpmVersion（既定は無効）を追加。指定時のみ最後に、同期元の
      node_modules\npm\package.json の version を読み、同期先と異なれば Invoke-NpmExe で install -g npm@<旧バージョン> を
      引数配列で実行する。結果は Kind NpmVersion（Installed・Skipped・WhatIf・Failed）。バージョンは x.y.z（接尾辞可）に限って検証。
      異なる・接尾辞・同一・未指定・-WhatIf・非0終了・例外・読めない・形式不正・中継をテスト
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 73件中73件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-012
- date: 2026-12-13 10:30
  summary: corepack enable の再適用を追加
  details:
    変更内容: >-
      内部関数 Invoke-CorepackExe（同期先の node.exe で corepack.js を直接起動）を追加。Sync-NvmPackage が npmrc の後に、
      同期元直下の yarn.cmd・pnpm.cmd（npm で入れたものを除く）を検出し、検出した名前だけを enable --install-directory
      <同期先> で有効化する。同期先に corepack.js が無ければ Skipped、-WhatIf は WhatIf、非0終了・例外は Failed。
      -SkipCorepack を Sync-NvmPackage と Invoke-NvmSync に追加。シム検出・引数・Skipped・WhatIf・失敗・非公開をテスト
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 63件中63件成功、markdownlint・validate-records・scan-secrets 合格。
      Invoke-CorepackExe の実プロセス起動は未検証（BL-013 の実機確認で確認する）
    関連ID:
      - BL-011
- date: 2026-12-13 10:00
  summary: グローバル npmrc のコピーと結果オブジェクトの Kind を追加
  details:
    変更内容: >-
      Sync-NvmPackage でパッケージの後に旧版の etc\npmrc を新版の同じ位置へコピーする処理を追加（既存は上書きせず
      Skipped、-WhatIf は WhatIf、例外は Failed、旧版に無ければ結果なし）。-SkipNpmrc を Sync-NvmPackage と
      Invoke-NvmSync に追加。結果オブジェクトへ Kind（Package・Npmrc）を追加し、内部関数 New-NvmSyncResult で生成する。
      Failed の Write-Error をパッケージと設定で分けた。TestDrive と Mock でテストを追加
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - README.md
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 50件中50件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-010
- date: 2026-12-12 15:30
  summary: レビュー指摘の修正（入力検証・構文検査の堅牢化・native 呼び出しのエラー処理）
  details:
    変更内容: >-
      DESIGN.md の品質ゲート記述を確定済みへ更新。構文検査スクリプトは対象0件で終了コード1とし、-Root 引数を追加して
      0件・構文エラー・正常の3経路をテスト。From・To・Version を ConvertTo-NvmVersion で x.y.z に限定。
      先頭が - のパッケージ名は Failed として install しない。Invoke-NvmExe・Invoke-NpmExe は関数内で
      ErrorActionPreference を Continue にして終了コードで判定（Invoke-NvmExe は偽の nvm.cmd でテスト、
      Invoke-NpmExe の実プロセス起動は未検証）
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - scripts/check-powershell-syntax.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査、Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、
      validate-records.py、scan-secrets.py）。脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 41件中41件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-009
- date: 2026-12-12 14:30
  summary: ラッパーコマンド nvmsync（Invoke-NvmSync）を追加
  details:
    変更内容: >-
      nvmsync install <ver> [-From] を実装。同期元の既定を nvm current の出力から取得し、nvm install の成功時のみ
      Sync-NvmPackage へ From・To・Exclude・PreserveVersion・WhatIf を引き渡す。nvm install の失敗時は同期せず
      例外にする。nvm use は実行しない。テストは Invoke-NvmExe と Sync-NvmPackage をモック
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psd1
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査 scripts/check-powershell-syntax.ps1、
      Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、validate-records.py、scan-secrets.py）。
      脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 35件中35件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-006
- date: 2026-12-12 14:00
  summary: Sync-NvmPackage にパッケージ単位の結果オブジェクトと要約を追加
  details:
    変更内容: >-
      パッケージ単位の失敗（非0終了・例外）を捕捉して残りを継続し、結果オブジェクト
      （Name・Version・Status〔Installed/Skipped/Excluded/Failed/WhatIf〕・Message）を出力。件数の要約を
      Write-Information で表示し、失敗が1件以上なら Write-Error する。一部失敗・WhatIf のテストを追加
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      CLAUDE.md の品質ゲート定義の全ゲート（構文検査 scripts/check-powershell-syntax.ps1、
      Invoke-Pester -Path tests -EnableExit、markdownlint-cli2、validate-records.py、scan-secrets.py）。
      脆弱性チェックは対象外
    検証結果: >-
      成功 - 構文検査エラー0、Pester 27件中27件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-005
- date: 2026-12-12 13:30
  summary: PowerShell モジュール向けに品質ゲート定義を確定（追加導入なし）
  details:
    変更内容: >-
      ユーザー決定（BL-001 は A で進める）に従い、CLAUDE.md の品質ゲート表の replace-me 4行を置き換えた。
      フォーマット/静的解析と型検査は PowerShell パーサーによる構文検査（新規 scripts/check-powershell-syntax.ps1）、
      単体テストは Invoke-Pester -Path tests -EnableExit（Pester 3.4）、脆弱性チェックは依存パッケージが無いため対象外。
      Install-Module は行っていない。CLAUDE.md は未追跡のベースラインファイルのため本コミットで初めて追加した
    変更ファイル:
      - CLAUDE.md
      - scripts/check-powershell-syntax.ps1
      - docs/records/managed/BACKLOG.md
      - docs/records/managed/EXECUTE.md
      - CHANGELOG.md
    検証コマンド: >-
      scripts/check-powershell-syntax.ps1 ／ Invoke-Pester -Path tests -EnableExit ／ markdownlint-cli2 ／
      validate-records.py ／ scan-secrets.py
    検証結果: >-
      成功 - 構文検査エラー0（3ファイル）、Pester 21件中21件成功、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-001
- date: 2026-12-12 13:00
  summary: Sync-NvmPackage を追加
  details:
    変更内容: >-
      同期元と同期先の差分（導入済み・リンク・既定除外 npm と corepack・-Exclude を除く）を、同期先の node.exe と
      npm-cli.js を直接起動して npm install -g する Sync-NvmPackage を実装。-PreserveVersion、-WhatIf、
      From と To の検証に対応。テストは Mock した Invoke-NpmExe の呼び出しを検証
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psd1
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      Invoke-Pester -Path tests -EnableExit ／ PowerShell パーサーによる構文検査 ／ markdownlint-cli2 ／
      validate-records.py ／ scan-secrets.py
    検証結果: >-
      成功 - Pester 21件中21件成功、構文検査エラー0、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-004
- date: 2026-12-12 12:30
  summary: Get-NvmGlobalPackage を追加
  details:
    変更内容: >-
      v<ver>\node_modules を走査してグローバルパッケージの名前・バージョン・IsLink を返す Get-NvmGlobalPackage を実装。
      スコープ付き、package.json 欠落（警告してスキップ）、リンク（ジャンクション）、存在しないバージョンのテストを追加
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psd1
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      Invoke-Pester -Path tests -EnableExit ／ PowerShell パーサーによる構文検査 ／ markdownlint-cli2 ／
      validate-records.py ／ scan-secrets.py
    検証結果: >-
      成功 - Pester 15件中15件成功、構文検査エラー0、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-003
- date: 2026-12-12 12:00
  summary: NvmPackageSync モジュールの骨格と nvm ルート解決を追加
  details:
    変更内容: >-
      PowerShell モジュールの骨格を作成。Get-NvmRoot（NVM_HOME 優先、無ければ nvm root の出力を解析）と、
      外部コマンドを集約した内部関数 Invoke-NvmExe・Invoke-NpmExe を実装。Pester 3.4 のテストを追加。
      日本語を含む PowerShell ファイルは UTF-8 BOM 付きで保存（5.1 の文字化け対策）。DESIGN.md を新規作成
    変更ファイル:
      - src/NvmPackageSync/NvmPackageSync.psd1
      - src/NvmPackageSync/NvmPackageSync.psm1
      - tests/NvmPackageSync.Tests.ps1
      - docs/records/managed/DESIGN.md
      - docs/records/managed/EXECUTE.md
      - docs/records/managed/BACKLOG.md
      - CHANGELOG.md
    検証コマンド: >-
      Invoke-Pester -Path tests -EnableExit ／ PowerShell パーサーによる構文検査 ／ markdownlint-cli2 ／
      validate-records.py ／ scan-secrets.py
    検証結果: >-
      成功 - Pester 7件中7件成功、構文検査エラー0、markdownlint・validate-records・scan-secrets 合格
    関連ID:
      - BL-002
```
<!-- COPILOT_RECORDS:END -->
