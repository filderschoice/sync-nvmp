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
  依存: []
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
  依存: []
```

<!-- COPILOT_RECORDS:END -->
