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
    (1) BL-022・BL-023 の判断は済み（履歴はそのまま公開、規約類は個人運用に合わせて公開）。(2) About の説明文とトピック（例 powershell、nvm-windows、npm、nodejs）を設定する。
    (3) Issues の有効化、Discussions・Wiki・Projects の要否を決める。(4) main のブランチ保護（PR 必須、force push と削除の禁止。作成者本人の承認は GitHub に数えられないため、
    コードオーナーのレビュー必須は有効にしないか管理者バイパスを使う。
    CODEOWNERS は filderschoice のみ）。(5) Secret scanning と push protection、Private vulnerability reporting を有効にする
    （SECURITY.md の窓口は BL-026 で Private vulnerability reporting を前提に書く）。(6) Dependabot alerts は依存パッケージが無いため任意。
    (7) アカウントのメール設定（Keep my email addresses private と、公開メールを含む push の拒否）を BL-022 の結論に合わせる。
    (8) public 化の後、リポジトリのトップでライセンスが MIT と検出され、README・LICENSE・SECURITY.md が表示されることを確かめる。
  優先度: P2
  状態: 未着手
  担当: ユーザー
  完了条件: >-
    上記 (1)〜(8) を実施または「不要」と判断した結果がユーザーから報告され、public 化の後にライセンスが MIT と表示されている
  依存: []
  根拠: >-
    GitHub の設定変更と public 化は権限・外部への公開に関わり、エージェントの許可範囲（guardrails 12.2）の外にあるため、
    1件の人手検証へまとめた。
```

<!-- COPILOT_RECORDS:END -->
