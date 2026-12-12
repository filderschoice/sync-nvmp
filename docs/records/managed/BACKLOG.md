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
    scripts\uninstall.ps1 で取り除けること（リポジトリ側のファイルが消えないこと）を確認する
  優先度: P2
  状態: 未着手
  担当: ユーザー
  完了条件: >-
    実機で自動読み込み、ジャンクションの更新反映、非上書きと -Force、ドライラン、解除の5点が期待どおりであることを
    ユーザーが確認し、結果を記録する
  依存:
    - BL-015
    - BL-016
  根拠: >-
    実環境の PSModulePath（利用者の Documents 配下）へ書き込むため、自動検証の対象外とし、ループの完了判定から除外する。
    単体テストは -ModulesRoot で一時ディレクトリへ差し替えて行う
- id: BL-016
  区分: 機能追加
  タスク内容: >-
    scripts\uninstall.ps1 を追加し、install.ps1 が配置したモジュール（ジャンクションまたはコピー）を取り除く。
    あわせて README の導入手順（install.ps1 を推奨とし、Import-Module と $PROFILE 追記は代替手段として残す）と
    DESIGN.md を更新する
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    install.ps1 と同じ -ModulesRoot で、ジャンクションは対象（リポジトリ側）を消さずにリンクだけ削除し、コピーは削除し、
    NvmPackageSync 以外の項目と存在しない場合は変更せず、-WhatIf に対応し、Pester で一時ディレクトリに対して検証できている。
    README と DESIGN.md が更新されている
  依存:
    - BL-015
  根拠: >-
    仕様の既定値は BL-015 の根拠に従う。解除はジャンクションならリンクのみを削除する（ジャンクション先のファイルを
    再帰削除しない）ことが安全性の要件
- id: BL-015
  区分: 機能追加
  タスク内容: >-
    scripts\install.ps1 を追加し、モジュール（src\NvmPackageSync）を利用者単位の PSModulePath 配下
    （Documents\WindowsPowerShell\Modules\NvmPackageSync。PowerShell 7 を使う環境では Documents\PowerShell\Modules も）へ配置して、
    以後 Import-Module なしに nvmsync で自動読み込みされるようにする。既定はリポジトリへのジャンクション、-Copy でコピー。
    管理者権限は不要。-ModulesRoot で配置先を差し替え可能（テスト用）。-WhatIf 対応。既存のインストールは上書きせず知らせ、
    -Force で置き換える。モジュール本体（src）は変更しない。scripts\check-powershell-syntax.ps1 の検査対象へ scripts 配下の
    ps1 を加える（ゲートのコマンド行は変えない）
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    -ModulesRoot を一時ディレクトリにした Pester テストで、ジャンクション作成・-Copy・既存の非上書き・-Force による置き換え・
    -WhatIf・src が無い場合のエラーが検証できている。構文検査が scripts 配下も対象にしている。全品質ゲートが成功する
  依存: []
  根拠: >-
    案Aとしてユーザーが選択・承認済みの仕様。既定値として、配置先は Documents の実パス（[Environment]::GetFolderPath
    ('MyDocuments')。OneDrive 等でリダイレクトされていても PSModulePath と一致する）、PowerShell 7 向けは pwsh があるとき
    または PowerShell\Modules が既にあるときだけ追加する。ジャンクションは New-Item -ItemType Junction（5.1 互換、管理者権限不要）
    で作る。実環境の PSModulePath への書き込みは利用者が install.ps1 を実行したときだけで、テストは一時ディレクトリに限る
- id: BL-013
  区分: 人手検証
  タスク内容: >-
    実機の nvm-windows 1.2.2 で、旧バージョンに etc\npmrc と corepack の yarn・pnpm シムがある状態から
    nvmsync install <新ver> を実行し、npmrc がコピーされること（新版に既存の npmrc があれば上書きされないこと）、
    新版で yarn・pnpm が使えること、-SyncNpmVersion 指定時のみ新版の npm が旧版と同じバージョンになること、
    -WhatIf で何も変更されないことを確認する。corepack を同梱しない Node.js（v25 以降）を同期先にした場合の表示も確認する
  優先度: P2
  状態: 未着手
  担当: ユーザー
  完了条件: >-
    実機で npmrc のコピーと非上書き、corepack の再適用、npm のバージョン追従（指定時のみ）、ドライランの4点が
    期待どおりであることをユーザーが確認し、結果を記録する
  依存: []
  根拠: >-
    実機の nvm・npm・corepack と npm レジストリ（外部通信）を使うため自動検証の対象外とし、ループの完了判定から除外する。
    BL-008 は実装済みの同期を対象に依存なしで着手できる状態のため拡張せず、新機能の確認を別項目に分けた。
    npmrc には認証トークンが含まれ得るため、確認結果の記録にファイルの内容を書かない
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
```

<!-- COPILOT_RECORDS:END -->
