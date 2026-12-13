<!-- markdownlint-disable-file MD041 -->
<!-- AIエージェント専用未対応事項記録ファイル（ユーザ編集禁止） -->
<!-- このファイルはAIエージェントがプロンプト指示の処理実行時のみ自動更新します。 -->
<!-- schema: records.backlog.v1 -->

<!-- COPILOT_RECORDS:BEGIN -->

```yaml
- id: BL-027
  区分: 人手検証
  タスク内容: >-
    リポジトリを public にする前後に、GitHub 上でユーザーが行う設定を確認する（エージェントは GitHub の設定を変更しない）。
    (1) public 化の前に BL-022・BL-023 の判断を済ませる。(2) About の説明文とトピック（例 powershell、nvm-windows、npm、nodejs）を設定する。
    (3) Issues の有効化、Discussions・Wiki・Projects の要否を決める。(4) main のブランチ保護（PR 必須、force push と削除の禁止。
    コードオーナーのレビュー必須は BL-023 の結論に合わせる）。(5) Secret scanning と push protection、Private vulnerability reporting を有効にする
    （SECURITY.md の窓口は BL-026 で Private vulnerability reporting を前提に書く）。(6) Dependabot alerts は依存パッケージが無いため任意。
    (7) アカウントのメール設定（Keep my email addresses private と、公開メールを含む push の拒否）を BL-022 の結論に合わせる。
    (8) public 化の後、リポジトリのトップでライセンスが MIT と検出され、README・LICENSE・SECURITY.md が表示されることを確かめる。
  優先度: P2
  状態: 未着手
  担当: ユーザー
  完了条件: >-
    上記 (1)〜(8) を実施または「不要」と判断した結果がユーザーから報告され、public 化の後にライセンスが MIT と表示されている
  依存:
    - BL-022
    - BL-023
    - BL-024
    - BL-026
  根拠: >-
    GitHub の設定変更と public 化は権限・外部への公開に関わり、エージェントの許可範囲（guardrails 12.2）の外にあるため、
    1件の人手検証へまとめた。
- id: BL-026
  区分: 品質ゲート
  タスク内容: >-
    公開向けに SECURITY.md をリポジトリ直下へ追加する（現在は存在しない）。脆弱性の報告は公開 Issue ではなく
    GitHub の Private vulnerability reporting（Security タブの Report a vulnerability）を使うよう案内し、対象版（最新の main のみ）、
    秘密情報を報告に含めないこと、本モジュールが外部通信をせずローカルの nvm・npm を起動するだけであることを書く。
    README.md の末尾へ「サポート・脆弱性の報告」の節を設けて SECURITY.md へリンクする。
    窓口にメールアドレスは書かない。CODE_OF_CONDUCT は本タスクの対象外とする。
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    SECURITY.md が存在し、報告窓口が Private vulnerability reporting で、メールアドレスを含まない。README から SECURITY.md へリンクされ、
    Markdown の静的解析（件数一致を含む）とリンク先の存在確認が合格する
  依存: []
  根拠: >-
    個人運用の小規模モジュールで、メール窓口を公開すると BL-022 と同じ露出が生じるため、窓口は GitHub の非公開報告機能を既定とした。
    CODE_OF_CONDUCT は外部からの共同開発を前提としないため既定では追加しない（要望があれば別途起票する）。
- id: BL-025
  区分: 品質ゲート
  タスク内容: >-
    src/NvmPackageSync/NvmPackageSync.psd1 の公開用メタデータを整える。現状は Author が 'NvmPackageSync contributors' で、
    Copyright・CompanyName・PrivateData が無い。Author を 'filderschoice'、Copyright を '(c) 2026 filderschoice' にし、
    PrivateData.PSData へ LicenseUri（リポジトリの LICENSE への URL）、ProjectUri（https://github.com/filderschoice/sync-nvmp）、
    Tags（nvm、nvm-windows、npm、node、Windows など。空白を含めない）を追加する。ModuleVersion は 0.1.0 のまま変えない。
    tests へ Test-ModuleManifest が成功し、Author・LicenseUri・ProjectUri が期待値であることを確かめるテストを追加する。
    PowerShell Gallery への公開は対象外（外部サービスへの発信のため行わない）。
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    psd1 に上記の項目があり、Test-ModuleManifest が成功する。構文検査と単体テストが全件成功する。FunctionsToExport など既存の公開範囲は変わらない
  依存:
    - BL-024
  根拠: >-
    バージョンは公開によって機能が変わらないため 0.1.0 を維持した。URL は origin のリモートから取ったリポジトリ名を使い、
    リポジトリ名を変える場合は本タスクの前に知らせてもらう前提とした。
- id: BL-024
  区分: 品質ゲート
  タスク内容: >-
    リポジトリ直下に LICENSE が無い（作業ツリーと履歴の双方で未作成）。MIT License の標準文面で
    「Copyright (c) 2026 filderschoice」とした LICENSE を追加する（ユーザー決定。氏名は書かない）。
    README.md の末尾へ「ライセンス」の節を設け、MIT であることと LICENSE へのリンクを書く。
    ライセンスの対象範囲（エージェント規約やテンプレートを含めるか）は BL-023 の結論で README の記述を調整する。
  優先度: P1
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    LICENSE が MIT の標準文面と一致し、著作権表記が「Copyright (c) 2026 filderschoice」である。README にライセンス節と LICENSE へのリンクがあり、
    Markdown の静的解析（件数一致を含む）が合格する
  依存: []
- id: BL-023
  区分: 品質ゲート
  タスク内容: >-
    開発用のエージェント規約・ガバナンス文書を public リポジトリに置いてよいか、どう整えるかを決める。調査した事実は次のとおり。
    (a) 秘密情報スキャンは全履歴（空ツリーから HEAD まで、各コミット単体）で検出なし。作業ツリーにローカルの絶対パス・メールアドレスは無い
    （テストに現れるユーザーフォルダのパスは架空のユーザー名、templates のメールは example.com のプレースホルダ）。
    (b) .github/CODEOWNERS が実在しない組織のチーム（your-org のプレースホルダ）を指しており、public では無効な所有者として警告され、
    コードオーナーのレビュー必須を設定すると誰も承認できない。
    (c) CONTRIBUTING.md のレビュー要件が、セキュリティ担当・プライバシー担当・プロダクトオーナーの承認を前提にしている。
    rules/guardrails-*.md の責任者は「AIガバナンス委員会」で、個人運用の実態と一致しない。
    (d) CLAUDE.md・CONTRIBUTING.md・docs/guidelines/・templates/・.claude/（skills・agents・hooks・settings.json）・.github/ の規約類は
    別の配布元リポジトリから取り込んだもので、配布元が公開されていない場合、配布元の内容を MIT で公開することになる。
    .claude/settings.json にユーザー固有の値は無い。
    (e) docs/records/ と CHANGELOG.md には実機確認の環境（nvm・PowerShell・Node の版）が書かれているが、個人を特定する情報は無い。
  優先度: P1
  状態: 要確認
  担当: ユーザー
  完了条件: >-
    ユーザーが次の選択肢から方針を決め、その方針に沿った実装タスクが BACKLOG へ起票されている。
    選択肢1 そのまま公開し、README に「開発用のエージェント規約で、モジュールの利用には不要」と明記する（作業最小、プレースホルダが残る）。
    選択肢2 公開したうえで CODEOWNERS を filderschoice へ置き換え、レビュー要件と責任者を個人運用へ合わせる（CONTRIBUTING.local.md を新設。
    配布元からの取り込みと差分が出る）。
    選択肢3 規約類を削除して別管理にする（自律ループやフック等の運用が使えなくなり、履歴には残る）
  依存: []
  根拠: >-
    公開範囲・権限（CODEOWNERS）・第三者（配布元）の内容の公開に関わる判断のため、エージェントでは確定させず要確認とした。
- id: BL-022
  区分: 品質ゲート
  タスク内容: >-
    全9コミットの author のメールが個人のフリーメールのアドレスで、public 化すると履歴から誰でも取得できる（committer は8件が GitHub の noreply、
    1件が author と同じアドレス）。作業ツリーには含まれない。noreply へ変えるには履歴の書き換えと force push が必要で、
    エージェントの禁止操作（guardrails 12.2）にあたるため、実施の要否と方法をユーザーが決める。
  優先度: P1
  状態: 要確認
  担当: ユーザー
  完了条件: >-
    ユーザーが次の選択肢から方針を決め、必要な作業をユーザー自身が実施した（または不要と判断した）ことが記録されている。
    選択肢1 そのまま公開する（作業なし。メールが恒久的に公開されスパムや名寄せの対象になる）。
    選択肢2 ユーザーが手元で git filter-repo などにより author と committer を GitHub の noreply へ書き換えて force push する
    （コミットハッシュが全て変わり、マージ済み PR 1〜8 の表示と既存クローンが不一致になる。public 化の前に行う必要がある）。
    選択肢3 現在の内容を1コミットにまとめた新しい履歴で公開する（メールは消えるが開発履歴と PR の経緯を失う）。
    いずれの場合も、今後のコミット用に git の user.email を noreply にし、GitHub のメール非公開設定を有効にする（BL-027）
  依存: []
  根拠: >-
    個人情報の公開と履歴の書き換え（禁止操作）に関わるため、エージェントでは実施せず要確認とした。
```

<!-- COPILOT_RECORDS:END -->
