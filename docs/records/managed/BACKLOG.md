<!-- markdownlint-disable-file MD041 -->
<!-- AIエージェント専用未対応事項記録ファイル（ユーザ編集禁止） -->
<!-- このファイルはAIエージェントがプロンプト指示の処理実行時のみ自動更新します。 -->
<!-- schema: records.backlog.v1 -->

<!-- COPILOT_RECORDS:BEGIN -->

```yaml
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
  依存:
    - BL-010
    - BL-011
    - BL-012
  根拠: >-
    実機の nvm・npm・corepack と npm レジストリ（外部通信）を使うため自動検証の対象外とし、ループの完了判定から除外する。
    BL-008 は実装済みの同期を対象に依存なしで着手できる状態のため拡張せず、新機能の確認を別項目に分けた。
    npmrc には認証トークンが含まれ得るため、確認結果の記録にファイルの内容を書かない
- id: BL-012
  区分: 機能追加
  タスク内容: >-
    npm 自体のバージョン追従をオプションで追加する。Sync-NvmPackage と Invoke-NvmSync にスイッチ -SyncNpmVersion を追加し
    （既定は無効）、指定時のみ旧版の v<ver>\node_modules\npm\package.json の version を読み、新版の npm と異なれば
    Invoke-NpmExe で新版へ install -g npm@<旧バージョン> を実行する。結果は BL-010 の結果オブジェクト（Kind は NpmVersion、
    Name は npm）で出し、同じなら Skipped、-WhatIf なら WhatIf、非0終了・例外・旧版の version が読めない・形式不正なら
    Failed（理由つき）とする。パッケージの同期と npmrc・corepack の処理の後に実行する。
    Pester 3.4 のモックでテストを追加し、DESIGN.md（R-04・R-05）と README.md に反映する
  優先度: P2
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    スイッチ未指定で npm を呼ばないこと（既存テストの Invoke-NpmExe の呼び出し回数が変わらない）、指定時の
    install -g npm@<ver> の引数、同一バージョンの Skipped、-WhatIf、失敗時の Failed をテストし、品質ゲートがすべて成功する。
    DESIGN.md と README.md に記載がある
  依存:
    - BL-010
  根拠: >-
    既定値で決めたこと。スイッチ名は動作を表す -SyncNpmVersion とした。実行順を最後にしたのは、npm の入れ替えに
    失敗しても同梱の npm でのパッケージ同期を先に終えられるため。旧バージョンの文字列は x.y.z（プレリリース接尾辞を許す）
    に限って検証し、引数配列で渡す（文字列連結でコマンドを組み立てない既存方針の維持）。旧版の npm が新版の同梱より
    古い場合も指定どおり入れる（ユーザーが明示的に指定したときだけ動くため）。外部通信は既存の npm install -g と同じ
    レジストリ接続に限られ、新たな外部サービスや権限を伴わない
- id: BL-011
  区分: 機能追加
  タスク内容: >-
    corepack enable の再適用を追加する。旧版ディレクトリ直下に yarn.cmd・pnpm.cmd があり、かつ旧版の node_modules に
    同名のグローバルパッケージが無い（npm で入れたものではない）場合に corepack 由来とみなし、新版の corepack で
    検出した名前だけを有効化する（新版の node.exe で node_modules\corepack\dist\corepack.js を直接起動し、
    enable --install-directory <新版ディレクトリ> <yarn・pnpm のうち検出したもの>）。外部起動は Invoke-NpmExe と同じ形の
    内部関数 Invoke-CorepackExe に集約して非公開とする。結果は BL-010 の結果オブジェクト（Kind は Corepack、Name は corepack）で、
    成功は Installed、-WhatIf は WhatIf、新版に corepack.js が無ければ Skipped（同梱されていない旨）、非0終了・例外は Failed。
    旧版にシムが無ければ結果を出さない。スイッチ -SkipCorepack で無効化できる。
    Pester 3.4 のモックと TestDrive でテストを追加し、DESIGN.md（R-02・R-04・R-05）と README.md に反映する
  優先度: P1
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    シムの検出（yarn のみ・pnpm のみ・両方・npm で入れた yarn は対象外・無し）、corepack 起動の引数、新版に corepack が無い場合、
    -WhatIf、-SkipCorepack、失敗時の Failed、Invoke-CorepackExe が公開されないことをテストし、品質ゲートがすべて成功する。
    DESIGN.md と README.md に記載がある
  依存:
    - BL-010
  根拠: >-
    既定値で決めたこと。引数なしの corepack enable は旧版で使っていなかったシムまで作るため、検出した名前だけを渡す。
    --install-directory を明示するのは、nvm use をせずに起動したとき書き込み先を新版ディレクトリに限るため（管理者権限を要さない）。
    npm で入れた yarn・pnpm はパッケージの同期で入るため corepack の対象から外す。Node.js v25 以降は corepack を同梱しないため、
    その場合は失敗ではなく Skipped とする。既定で有効にするのはユーザーの指示が追従を求めているためで、無効化の手段を残す
- id: BL-010
  区分: 機能追加
  タスク内容: >-
    グローバル npmrc のコピーを追加する。Sync-NvmPackage で旧版の <nvmRoot>\v<ver>\etc\npmrc が存在すれば新版の同じ位置へ
    コピーする（etc が無ければ作る）。新版に既存の npmrc があれば上書きせず Skipped、-WhatIf なら WhatIf、成功は Installed、
    コピーの例外は Failed（理由つき。ファイルの内容は出さない）。旧版に無ければ結果を出さない。スイッチ -SkipNpmrc で無効化でき、
    Invoke-NvmSync へ -SkipNpmrc を中継する。あわせて結果オブジェクトへ Kind プロパティを追加し、既存のパッケージの結果は
    Package、本項目は Npmrc（Name は npmrc）とする。件数の要約は種類を問わず Status で数える既存の方式を維持する。
    Pester 3.4 の TestDrive でテストを追加し、DESIGN.md（R-04・R-05）と README.md に反映する
  優先度: P1
  状態: 未着手
  担当: AIエージェント
  完了条件: >-
    コピー・既存ファイルの非上書き・旧版に無い場合・-WhatIf・-SkipNpmrc・Invoke-NvmSync からの中継・既存の結果の
    Kind が Package であることをテストし、既存テストを含め品質ゲートがすべて成功する。DESIGN.md と README.md に記載がある
  依存: []
  根拠: >-
    既定値で決めたこと。結果は既存の Status（Installed・Skipped・WhatIf・Failed）を再利用し、要約と Write-Error の
    判定をそのまま使う。パッケージ名と区別するため Kind を追加する（プロパティの追加のみで既存のプロパティは変えない）。
    スイッチ名は既定で有効な処理を止める意味で -SkipNpmrc とした。npmrc は認証トークンを含み得るため、内容を読まず・
    表示せずにファイル単位でコピーし、テストのダミー内容にもトークン形式の文字列を使わない。同じ PC の同じユーザー領域内の
    コピーで外部送信を伴わない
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
