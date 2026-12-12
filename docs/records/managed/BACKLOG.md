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
  依存: []
```

<!-- COPILOT_RECORDS:END -->
