# 変更履歴

このリポジトリの主要な変更は本ファイルに記録します。

## 2026-12-24

- ダウンロードした zip のブロックを解除せずに `install.ps1 -Copy` すると、実行ポリシー `RemoteSigned` で `psm1` を
  読み込めない不具合に対応した（BL-030）。`install.ps1` は入手元の印を検出すると解除コマンドを警告し、`-Unblock` を
  指定したときだけ解除する。README（日英）へ対処を追記し、版を 0.1.1 にした。
- `v0.1.1` を GitHub Releases でプレリリースとして公開した（添付ファイルなし。タグは `b364da6`）。

## 2026-12-14

- README の英語版（README.en.md）を追加し、README.md との相互リンクを冒頭に置いた（BL-029）。GitHub には言語の自動切り替えが無いため、
  README.md（日本語）を既定のまま残し、英語版は別ファイルとした。英語版は README.md と同じ事実を訳したもので、他の文書の英訳は対象外とした。
- GitHub 上の設定の確認（BL-027）の結果を記録し、BL-027 を削除した。リポジトリはユーザーが public に切り替え済みで、
  ユーザーの指示によりエージェントが gh で次を設定・確認した。
  - About の説明文とトピック（powershell、nvm-windows、npm、nodejs、windows）を設定した。
  - Issues は有効のまま、Discussions と Wiki は無効のままで、いずれも変更していない（ユーザーが個別に判断したものではない）。
  - main のブランチ保護を設定した。PR 必須（必要な承認数 0）、コードオーナー必須レビューは無効、force push と削除は禁止、
    管理者には強制しない、ステータスチェックの必須化なし（CI が無いため）。private のときは GitHub Pro が必要で設定できず、
    public 化後に設定した。
  - Secret scanning、push protection、Private vulnerability reporting を有効にした（これらも private のままでは設定できず、
    public 化後に有効化した）。
  - Dependabot alerts は、依存パッケージが無いため設定していない（任意）。
  - アカウントのメール設定（Keep my email addresses private、公開メールを含む push の拒否）は、ユーザーが「不要」と判断した
    （実メールのまま運用する。履歴をそのまま公開する判断（BL-022）と一貫）。
  - public 化後に gh で、ライセンスが MIT と検出されることと、セキュリティポリシー（SECURITY.md）が検出されることを確認した。
    README・LICENSE・SECURITY.md の画面での目視は未確認。
- README.md を、GitHub Releases の zip で配布する前提の構成へ作り直した（前提、インストール、使い方、更新とアンインストール、
  開発者向け、動作確認の状況と既知の制約、ライセンス、サポート）。配布物はタグごとの Releases の zip（専用のパッケージ作成の仕組みは
  追加しない）とし、導入は `install.ps1 -Copy`、更新は `-Copy -Force` の再実行を案内する。`git clone` での利用は開発者向けとした（BL-028）。
- CONTRIBUTING.local.md へ、1名兼任のレビューは自己確認で代えることと、作成者本人の承認が数えられないためコードオーナーのレビュー必須は
  有効にしないか管理者バイパスを使うことを追記した。BL-027 の (4) にも同じ注意を足した。
- 公開前の判断を反映した。履歴は書き換えず、全コミットの author のメールが履歴から見える状態をユーザーが了承して「そのまま公開」とした（BL-022）。
- 規約類（CLAUDE.md・rules・.claude・.github など）は個人運用に合わせて整えた（BL-023）。CODEOWNERS の担当を GitHub ユーザー名へ置き換え、
  レビュー責任者の読み替えと規定ブランチ等を CONTRIBUTING.local.md へ新設し、README へ「規約類は開発用で利用には不要」と明記した。
  CONTRIBUTING.md と rules の本文は変更していない。
- psd1 へ公開用のメタデータ（Author・Copyright・Tags・LicenseUri・ProjectUri）を追加し、Test-ModuleManifest のテストを追加した（BL-025）。
- SECURITY.md を追加し（脆弱性は Private vulnerability reporting で報告、対象は最新の main）、README へ「サポート・脆弱性の報告」の節を設けた（BL-026）。
- LICENSE（MIT、Copyright (c) 2026 filderschoice）を追加し、README へライセンスの節を設けた（BL-024）。
- リポジトリの public 化に向けた準備を調査し、BACKLOG へ BL-022〜BL-027 を起票した。コミットの author のメールの公開（BL-022）と、
  エージェント規約・ガバナンス文書・CODEOWNERS のプレースホルダの扱い（BL-023）は要確認、LICENSE（MIT）と README のライセンス節（BL-024）、
  psd1 の公開用メタデータ（BL-025）、SECURITY.md（BL-026）は実装タスク、GitHub 上の設定（BL-027）は人手検証とした。
  全履歴の秘密情報スキャンは検出なしだった。

## 2026-12-13

- install.ps1 が Windows PowerShell 5.1 の `powershell -File` で「引数が空の文字列」により失敗する不具合を修正した。
  -SourcePath の既定値を param から本体へ移し、`powershell.exe -File` での回帰テストを追加した（BL-021）。
- BL-017 を BACKLOG から削除した。未確認だった3項目（実際の git pull の反映、-Force の復元失敗・退避削除失敗の警告表示、
  MyDocuments がリダイレクトされた環境での配置先）は、ユーザー判断により管理対象から外した（確認済みとは扱わない）。
  DESIGN.md へ「未確認」として残し、README へ既知の制約として追記した。
- README.md へ、本ツールを使う前提（nvm-windows のインストールと PATH、確認済みバージョン 1.2.2、対象外の nvm、
  PowerShell 5.1 以上、同期先の node と npm）を追記し、実機確認の状況の記述を現状へ直した。BL-020 を削除した。
- 実機の確認（BL-008）の結果を記録し、BL-008 を削除した。nvm-windows 1.2.2 で、旧版のパッケージが新版へ再インストールされること、
  -WhatIf で何も変更されないこと、存在しない名前のパッケージ（ダミー）を含めても他のパッケージが継続して入り、要約に Failed が出て
  失敗件数のエラーで終了することを確認した（ダミーが名前順で先頭でも継続）。逆方向の同期（旧版が新版より新しい場合）は、
  ユーザーが「逆方向の同期はない」と判断したため確認対象外とした。確認後に追加した版とダミーは削除し、元の状態へ戻した。
- 実機の確認（BL-013）の結果を記録した。nvm-windows 1.2.2・PowerShell 7.7.1 で、npmrc のコピーと非上書き、corepack の再適用
  （yarn・pnpm が新版で動作。v25.9.0 のように corepack を同梱しない同期先では Skipped と表示され npmrc はコピーされる）、
  -SyncNpmVersion 指定時のみ npm が旧版と同じバージョンになること、-WhatIf で何も変更されないことを確認し、BL-013 を削除した。
  パッケージの再インストールと -WhatIf は BL-008 の一部も確認できたが、失敗継続は未確認のため BL-008 を進行中で残した。
  旧版が新版より新しい方向（逆方向）の同期は未確認。確認後に追加した版は nvm uninstall で戻し、使用中の版は変わっていない。
- install.ps1 / uninstall.ps1 の実機確認（BL-017）の結果を記録した。PowerShell 7.7.1 と 5.1 で、自動読み込み・非上書き・
  ドライラン・解除・配置先の解決を確認した。-Force による実際の置き換え（ジャンクション→ジャンクション、→コピー→ジャンクション）も確認し、元の状態へ戻した。
  実際の git pull の反映などは未確認のため BL-017 を進行中で残した。
- install.ps1 の復元失敗時は退避先を警告して元の例外を再送出し、退避の削除失敗は警告して続行するようにした。
  テストの判定を厳密にし、README・DESIGN の保証範囲と既知の制約を追記した（BL-019）。
- install.ps1・uninstall.ps1 のレビュー指摘を修正した（-ModulesRoot の絶対パス化、-Force 時の psd1 確認、退避してから配置して失敗時は旧版へ戻す、
  配置先と元の包含関係の拒否、テスト追加、README と DESIGN の記述修正）（BL-018）。
- scripts\uninstall.ps1 を追加し、README の導入手順を install.ps1 推奨へ改めた（Import-Module・$PROFILE 追記は代替手段として残す）。
  DESIGN.md へ R-06 を追加した（BL-016）。
- scripts\install.ps1 を追加した（利用者単位の Modules 配下へジャンクションまたはコピーで配置、-Force・-WhatIf 対応）。
  構文検査の対象へ scripts 配下を加えた（BL-015）。
- モジュールの読み込みを毎回行わずに済むよう、利用者単位の Modules 配下へ配置する install.ps1・uninstall.ps1 を
  BACKLOG へ起票した（BL-015・BL-016）。実機での確認（BL-017）は人手検証とした。
- レビュー指摘を修正した。npmrc のコピーを上書きしない API に変更、npm バージョン検証の末尾改行の拒否、
  テストと README の補足を追加した（BL-014）。
- npm 自体のバージョン追従をオプション（-SyncNpmVersion、既定は無効）で追加した（BL-012）。
- corepack enable の再適用を追加した（旧版の yarn・pnpm のシムから検出、同期先の corepack を直接起動、-SkipCorepack で無効化）（BL-011）。
- グローバル npmrc のコピーを追加した（旧版の etc\npmrc を新版へコピー、既存は上書きしない、-SkipNpmrc で無効化）。
  結果オブジェクトへ Kind プロパティを追加した（BL-010）。
- nvm の切り替えで追従しない設定の同期（グローバル npmrc のコピー、corepack enable の再適用、npm 自体のバージョン追従）を
  BACKLOG へ起票した（BL-010〜BL-012）。実機での確認（BL-013）は人手検証とした。
- .gitignore から、このリポジトリで使っていない `*.log` と `*.tmp` を外した。

## 2026-12-12

- nvm-windows 向けグローバル npm パッケージ同期モジュール（NvmPackageSync）の作業を BACKLOG へ起票した
  （BL-001〜BL-008）。品質ゲート定義の確定（BL-001）はツール導入と CLAUDE.md の変更を伴うため要確認、
  実機の nvm での確認（BL-008）は人手検証とした。
- NvmPackageSync モジュールの骨格（nvm ルート解決・外部コマンド集約・Pester テスト）を追加し、DESIGN.md を作成した（BL-002）。
- Get-NvmGlobalPackage（node_modules 走査によるグローバルパッケージ一覧）を追加した（BL-003）。
- Sync-NvmPackage（差分の npm install -g、除外・-PreserveVersion・-WhatIf 対応）を追加した（BL-004）。
- CLAUDE.md の品質ゲート定義を PowerShell モジュール向けに確定した（追加導入なし。構文検査・Pester 3.4・脆弱性チェックは対象外）（BL-001）。
- Sync-NvmPackage に結果オブジェクト・件数要約・失敗の継続処理を追加した（BL-005）。
- ラッパーコマンド nvmsync（Invoke-NvmSync）を追加した（BL-006）。
- README.md を追加し、導入手順・使い方・既定の除外対象・テストの実行方法を記載した（BL-007）。
- レビュー指摘を修正した（バージョン文字列の検証、構文検査の0件検出、- 始まりのパッケージ名の拒否、native 呼び出しのエラー処理）（BL-009）。
