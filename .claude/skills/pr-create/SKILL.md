---
name: pr-create
description: Pull Requestを作成・更新するときのClaude Code側の実行手順。規範の正本（.github/instructions/pr.instructions.md と PULL_REQUEST_TEMPLATE.md）をghで反映する手順だけを扱う。未pushのブランチではPRを作れないこと（pushはユーザーが実行）、PowerShellで`--body`へ本文を渡すと引数分割が壊れる事故と`--body-file`での回避、未実行の品質ゲートをチェックしないことを含む。「PRを作成して」「PRの説明文を作って」「テンプレに沿ってPRを直して」「プルリクを出して」等の依頼で参照する。
model: haiku
---

# PR作成手順（Claude Code 用）

## 0. 規範の正本を先に読む（MUST）

| 読む順 | ファイル | 何が書いてあるか |
| --- | --- | --- |
| 1 | [`.github/instructions/pr.instructions.md`](../../../.github/instructions/pr.instructions.md) | 言語要件、本文の型、タイトル規約、チェックリストの扱い、PR作成の前提 |
| 2 | [`.github/PULL_REQUEST_TEMPLATE.md`](../../../.github/PULL_REQUEST_TEMPLATE.md) | **実際に使う本文の型**（チェックリスト節はこちらにしかない） |

**毎回この2ファイルを読んでから本文を組み立てます。** 節名だけで本文を作るとチェックリスト節が丸ごと抜けます。
本スキルは規範を複製せず、`gh` コマンドで確実に反映する手順だけを扱います。

## 1. 着手できる状態かを確認する（MUST）

```bash
git branch --show-current          # 規定ブランチ（既定 main）でないこと
git status --short                 # 未コミットの変更が残っていないこと
git log origin/HEAD..HEAD --oneline  # ローカルにしか無いコミットが無いこと
gh --version && git remote -v
```

- **作業ブランチの `git push` はユーザーが実行します。** エージェントは push しません
  （共通規約「ブランチ・コミット管理」）。未 push のブランチにはPRを作成できないため、
  push が済んでいなければ**本文案とpushコマンド例を提示して待ちます**。ここで先へ進もうとして
  `git push` を代行しないでください。
- PRの作成・更新はGitHub上へ公開される後戻りしにくい操作です。ユーザーから明示的に指示された
  場合にのみ実行します（`rules/guardrails-unified.v1.md` 3.2）。自律ループ実行モードでは行いません（12.2）。
  配布先の `.claude/settings.json` やフックが `gh` を止めていなくても、ループ中に実行しないことは本手順で守ります。
  マージ・クローズ・コメント等は、ユーザーから明示的に指示されたときだけ行います。

## 2. 差分を読む（MUST）

```bash
git log main..HEAD --oneline
git diff main...HEAD --stat
git diff main...HEAD
```

読まずに要約すると、実際の変更とズレた本文になります。

## 3. 品質ゲートを実行してから記載する（MUST）

実行するゲートの正本は `CLAUDE.md`「本リポジトリの品質ゲート定義」、チェックの付け方は
pr.instructions.md「チェックリストの扱い」です。
**実行して確認できた項目だけをチェックし、対象外の項目は理由を添えて未チェックのまま残します。**

ゲートは **PR に含める最後のコミットの状態で全ゲート**を実行します。品質ゲート定義が「段階」を定めていても、
自律ループの途中で実行した一部の段階の結果や、最後のコミットより前の実行結果で代えません。失敗があれば PR を作らずに直します。
秘密情報スキャンはステージ済みの変更が無いため既定の形では対象が空になります。
`python scripts/scan-secrets.py --range <規定ブランチ>...HEAD --require-changes` で PR に含めるコミット全体を検査し、
終了コード0を確かめます（検査対象が空なら2になり合格にならない。未コミットの変更が残っていれば先にコミットするか、
`--include-unstaged` で別に検査します）。

## 4. `gh pr create` / `gh pr edit` で反映する（MUST）

**本文にバッククォート（`` ` ``）やコードブロックを含む場合、PowerShellの `--body "..."` へ直接
埋め込まないでください。** PowerShellはバッククォートをエスケープ文字として解釈するため、
文字列が意図しない位置で分割され `accepts at most 1 arg(s), received 2` で失敗します（実際に踏んだ事故）。

本文をMarkdownファイルへ書き出し、`--body-file` で渡します。

```bash
gh pr create --base main --title "<日本語タイトル>" --body-file <一時ファイル>
gh pr edit <PR番号> --body-file <一時ファイル>   # 既存PRの本文を直す場合
```

- 一時ファイルは**リポジトリの追跡対象外**へ作成します。Claude Code ではシステムプロンプトが示す
  スクラッチパッドディレクトリを使います（無ければOSのTEMPディレクトリ）。リポジトリ配下へ置くと
  次のPRの差分へ混入します。
- タイトルに絵文字は付けません（pr.instructions.md「本文の型」）。
- PR説明文末尾の生成元表記（`🤖 Generated with ...`）は、セッションのハーネスが指示している場合に
  限り付けます。リポジトリの規約としては要求していません。

## 5. 反映を確認して後始末する（MUST）

```bash
gh pr view <PR番号> --json url,title,body -q .url
```

- 出力されたURLをユーザーへ提示します。
- 一時ファイルを削除します。
