<!-- markdownlint-disable-file MD041 -->
<!-- AIエージェント専用未対応事項記録ファイル（ユーザ編集禁止） -->
<!-- このファイルはAIエージェントがプロンプト指示の処理実行時のみ自動更新します。 -->
<!-- schema: records.backlog.v1 -->

<!-- COPILOT_RECORDS:BEGIN -->

```yaml
- id: BL-008
  区分: 人手検証
  タスク内容: >-
    実機の nvm-windows 1.2.2 で、グローバルパッケージを入れた旧バージョンから nvmsync install <新ver> を実行し、
    新バージョンへパッケージが再インストールされること、-WhatIf で何も変更されないこと、
    存在しないパッケージ名を含めても他のパッケージが継続して入り要約に失敗が出ることを確認する
  優先度: P2
  状態: 未着手
  担当: ユーザー
  完了条件: >-
    実機で同期・ドライラン・失敗継続の3点が期待どおりであることをユーザーが確認し、結果を記録する
  依存:
    - BL-006
  根拠: >-
    実機の nvm と npm レジストリ（外部通信）を使うため自動検証の対象外とし、ループの完了判定から除外する。
    単体テストはすべて nvm・npm をモックする前提
- id: BL-007
  区分: UX改善
  タスク内容: >-
    README.md へ導入手順（Import-Module・プロファイルへの追記）、使い方（nvmsync install / Sync-NvmPackage /
    Get-NvmGlobalPackage の例、-WhatIf・-Exclude・-PreserveVersion）、既定の除外対象、
    nvm use を自動実行しない理由、テストの実行方法（Invoke-Pester）を記載する
  優先度: P3
  状態: 未着手
  担当: AIエージェント
  完了条件: README.md が上記を網羅し、Markdown の静的解析が合格する
  依存:
    - BL-006
- id: BL-006
  区分: 機能追加
  タスク内容: >-
    ラッパーコマンド nvmsync（関数 Invoke-NvmSync のエイリアス）を実装する。nvmsync install <ver> [-From <ver>]
    は、同期元（既定は nvm current の結果）を控えてから nvm install <ver> を実行し、成功時のみ
    Sync-NvmPackage -From <同期元> -To <ver> を呼ぶ。nvm install の失敗時は同期せず非0相当のエラーを返す。
    -WhatIf・-Exclude を Sync-NvmPackage へ引き渡す。nvm use は実行しない
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    nvm をモックした Pester 3.4 のテスト（同期元の既定値、install 失敗時に同期しない、引数の引き渡し）が
    Invoke-Pester -Path tests -EnableExit で全件成功する
  依存:
    - BL-005
  根拠: >-
    nvm-windows には install 後フックが無いためラッパー方式とした（ユーザー決定の PowerShell モジュール形式に沿う）。
    nvm use は nvm-windows でシンボリックリンク作成に管理者権限を要し UAC を伴うため自動実行しない既定値を選んだ。
    利用者が明示的に切り替えるだけなので安全側
- id: BL-005
  区分: 機能追加
  タスク内容: >-
    Sync-NvmPackage でパッケージ単位の失敗を捕捉して残りを継続し、パッケージごとの結果オブジェクト
    （Name・Version・Status〔Installed/Skipped/Excluded/Failed/WhatIf〕・Message）をパイプラインへ出力する。
    最後に件数の要約を Write-Host ではなく Write-Information で表示し、失敗が1件以上なら Write-Error で知らせる
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    npm の一部失敗をモックしたテストで、後続パッケージが処理されること・結果オブジェクトの Status・
    要約の件数が検証され、Invoke-Pester -Path tests -EnableExit で全件成功する
  依存:
    - BL-004
- id: BL-004
  区分: 機能追加
  タスク内容: >-
    Sync-NvmPackage -From <ver> -To <ver> を実装する。BL-003 の一覧から、同期先に同名が既にあるもの・
    除外対象（既定 npm と corepack、-Exclude で追加）を除き、同期先の node.exe と npm-cli.js を直接起動して
    npm install -g を実行する。既定はパッケージ名のみ（最新版）、-PreserveVersion で name@version を指定する。
    SupportsShouldProcess で -WhatIf（ドライラン）に対応する。From と To が同じ・未インストールのときはエラー
  優先度: P1
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    npm 起動をモックした Pester 3.4 のテスト（差分計算、既定と追加の除外、-PreserveVersion、-WhatIf で
    npm を呼ばない、From と To の検証）が Invoke-Pester -Path tests -EnableExit で全件成功する
  依存:
    - BL-003
  根拠: >-
    既定を最新版の再インストールにしたのは nvm（Unix 版）の reinstall-packages と同じ挙動で、メジャー更新時の
    非互換を避けやすいため。同期先の npm をパスで直接起動するのは nvm use（管理者権限）を避けるため。
    いずれも利用者のローカル環境内で完結し、安全性に影響しない既定値
- id: BL-003
  区分: 機能追加
  タスク内容: >-
    Get-NvmGlobalPackage -Version <ver> を実装する。nvm のルート配下の v<ver>\node_modules を走査し、
    通常パッケージと @scope 配下のパッケージの package.json から名前とバージョンを読む。
    npm link 由来のリンク（ジャンクション・シンボリックリンク）は IsLink を付けて返し、同期対象にはしない
  優先度: P1
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    TestDrive 上の疑似ディレクトリ（通常・スコープ付き・package.json 欠落・存在しないバージョン）を使った
    Pester 3.4 のテストが Invoke-Pester -Path tests -EnableExit で全件成功する
  依存:
    - BL-002
  根拠: >-
    npm ls -g の実行ではなくディレクトリ走査を既定にした。非アクティブなバージョンでも npm を起動せずに読め、
    テストを外部プロセス無しで書けるため。読み取りのみで安全性に影響しない
- id: BL-002
  区分: 機能追加
  タスク内容: >-
    PowerShell モジュール NvmPackageSync の骨格（src/NvmPackageSync/NvmPackageSync.psd1・.psm1、tests/）を作り、
    nvm ルートの解決（NVM_HOME 環境変数、無ければ nvm root の出力）と、外部コマンド呼び出しを1か所へ集めた
    モック可能な内部関数（Invoke-NvmExe・Invoke-NpmExe）を実装する。DESIGN.md へ要件・コマンド体系・
    既定値・テスト方針を反映する
  優先度: P1
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    Import-Module でモジュールが読み込め、ルート解決のテスト（環境変数あり・なし、nvm root の出力解析）が
    Invoke-Pester -Path tests -EnableExit（Pester 3.4）で全件成功し、DESIGN.md が更新されている
  依存: []
  根拠: >-
    対象は Windows PowerShell 5.1 互換（Pester 3.4 が同梱されている環境で追加導入なしに検証できる）を既定とした。
    テスト記法は Pester 3.4 の Should Be 形式に限る。品質ゲート定義（BL-001）の確定を待たずに進められる範囲
- id: BL-001
  区分: 品質ゲート
  タスク内容: >-
    CLAUDE.md の品質ゲート定義のうち replace-me の4行（フォーマット/静的解析・型検査・単体テスト・脆弱性チェック）を
    PowerShell モジュール向けに確定して書き換える。ツールの導入（Install-Module で PSScriptAnalyzer・Pester 5 系）を
    行うかどうかの判断を含む
  優先度: P1
  状態: 要確認
  担当: ユーザー
  完了条件: >-
    ユーザーが方式を選び、CLAUDE.md の4行が実行可能なコマンドと合否基準（または対象外とその理由）に置き換わる
  依存: []
  根拠: >-
    CLAUDE.md の変更は全エージェント共通の規約変更、Install-Module は外部からのツール導入にあたるため要確認とした。
    選択肢の案は、A（追加導入なし）単体テストは Invoke-Pester -Path tests -EnableExit（Pester 3.4）、
    静的解析と型検査は PowerShell のパーサーによる構文検査、脆弱性チェックは依存パッケージが無いため対象外。
    B（導入あり）PSScriptAnalyzer の Invoke-ScriptAnalyzer と Pester 5 系を導入し、テスト記法を Should -Be へ移行する。
    A は即時に回せるが lint 相当が弱く、B は検査が強いが導入とテストの書き換えが要る
```

<!-- COPILOT_RECORDS:END -->
