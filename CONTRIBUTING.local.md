# コントリビューションガイド（リポジトリ固有）

本リポジトリは個人で運用しています。`CONTRIBUTING.md` と `rules/` の本文は配布元から取り込んだままとし、
個人運用での読み替えは本ファイルに書きます（具体化と追加に限り、ガードレールと禁止事項は緩めません）。

## 規定ブランチ

- 規定ブランチ: `main`

## レビュー責任者

`CONTRIBUTING.md`「レビュー要件」の各担当は、個人運用のため GitHub ユーザー `filderschoice` が兼任します
（`.github/CODEOWNERS` と一致）。

| 担当 | 担当者・チーム |
| --- | --- |
| セキュリティ担当 | `filderschoice` |
| プライバシー担当 | `filderschoice` |
| プロダクトオーナー | `filderschoice` |

個人運用では担当が1名の兼任のため、`CONTRIBUTING.md` の「各1名以上必須」のレビューは自己確認で代えます（実質セルフレビュー）。
GitHub は作成者本人の承認を数えないため、ブランチ保護の「コードオーナーのレビューを必須にする」は有効にしないか、
管理者のバイパスを使います。

`rules/guardrails-*.md` の「責任者: AIガバナンス委員会」は、本リポジトリでは `filderschoice` と読み替えます。

## 自律ループ実行モードの採否

- 採否: 採用（`CLAUDE.md` の自律ループ実行モードに従う。`git push` と public 化の操作は常にユーザーが実行する）

## 例外の追跡

- 追跡場所: `docs/records/managed/BACKLOG.md` へ期限付きで登録する

## ドキュメント構成（追加分）

| パス | 役割 | 詳細 |
| --- | --- | --- |
| `src/NvmPackageSync/` | モジュール本体 | `README.md` |
| `scripts/` | インストール・アンインストール・構文検査 | `README.md` |
| `tests/` | Pester 3.4 の単体テスト | `README.md` |

## その他の開発プロセス

なし
