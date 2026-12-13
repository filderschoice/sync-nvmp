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
    - BL-023
  根拠: >-
    GitHub の設定変更と public 化は権限・外部への公開に関わり、エージェントの許可範囲（guardrails 12.2）の外にあるため、
    1件の人手検証へまとめた。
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
```

<!-- COPILOT_RECORDS:END -->
