<!-- markdownlint-disable-file MD041 -->
<!-- AIエージェント専用未対応事項記録ファイル（ユーザ編集禁止） -->
<!-- このファイルはAIエージェントがプロンプト指示の処理実行時のみ自動更新します。 -->
<!-- schema: records.backlog.v1 -->

<!-- COPILOT_RECORDS:BEGIN -->

```yaml
- id: BL-017
  区分: 人手検証
  タスク内容: >-
    実機（PowerShell 5.1 と、使っていれば PowerShell 7）で scripts\install.ps1 を実行して利用者の Modules 配下へ配置し、
    新しいセッションで Import-Module なしに nvmsync が使えること、既定のジャンクションでは git pull の変更が
    反映されること、既存のインストールがあるときは上書きせず知らせること（-Force で置き換え）、-WhatIf で何も変更されないこと、
    scripts\uninstall.ps1 で取り除けること（リポジトリ側のファイルが消えないこと）を確認する。
    あわせて既定の配置先の解決（MyDocuments が OneDrive 等でリダイレクトされた環境、pwsh の有無による PowerShell\Modules への追加）が
    実際の PSModulePath と一致することを確認する。
    また、-Force での置き換え時の復元失敗・退避削除失敗の警告表示（自動テスト未検証）も、再現できる環境があれば確認する。
    2026-12-13 に PowerShell 7.7.1 と Windows PowerShell 5.1（MyDocuments は ユーザープロファイル直下の Documents でリダイレクトなし、
    pwsh あり）で実施済み。確認できた範囲は次のとおり。
    新しいセッションで Import-Module なしに nvmsync が使えること（5.1・7 とも）、両ジャンクション経由とリポジトリで
    NvmPackageSync.psm1 のハッシュが一致すること、既存ありの再実行が Skipped になること、
    install -WhatIf・install -Force -WhatIf・uninstall -WhatIf が何も変更しないこと、uninstall でリンクだけが消えてリポジトリ側の
    ファイルが残ること（git status もクリーン）、配置先の解決が実際の PSModulePath と一致すること。確認後は再配置して元の状態に戻した。
    実際の -Force による置き換え（ジャンクション→ジャンクション、→コピー→ジャンクション）も同日に確認済み。
    いずれも Status は Replaced（既存を置き換えた場合の表示）、ジャンクションは同じ Target のまま、コピー配置は実ディレクトリ（Mode は Copy）で、
    リポジトリ側のファイル数と git status は不変、退避ディレクトリは残らず、5.1・7 の新しいセッションで nvmsync が使えた。
    最終状態は両方ジャンクション（Target はリポジトリの src\NvmPackageSync）で確認前と同じ。
    未確認は、実際の git pull による更新の反映、復元失敗・退避削除失敗の警告表示、
    OneDrive 等でリダイレクトされた MyDocuments
  優先度: P2
  状態: 進行中
  担当: ユーザー
  完了条件: >-
    実機で自動読み込み、ジャンクションの更新反映、非上書きと -Force、ドライラン、解除の5点が期待どおりであることを
    ユーザーが確認し、結果を記録する。自動読み込み・ドライラン・解除・-Force による置き換えは確認済み。ジャンクションの更新反映（実際の git pull）は
    未確認のため、確認待ち
  依存: []
  根拠: >-
    実環境の PSModulePath（利用者の Documents 配下）へ書き込むため、自動検証の対象外とし、ループの完了判定から除外する。
    単体テストは -ModulesRoot で一時ディレクトリへ差し替えて行う。実機の確認は一部のみのため、削除せず進行中として残す
```

<!-- COPILOT_RECORDS:END -->
