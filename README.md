# NvmPackageSync

nvm-windows で `nvm install` により別バージョンの Node.js を入れたとき、元のバージョンへ入れていた
グローバル npm パッケージを新しいバージョンへ同期する PowerShell モジュールです。

- 対象: Windows PowerShell 5.1 以上、nvm-windows
- 動作確認は nvm-windows 1.2.2 のみです。nvm-sh・fnm・Volta など nvm-windows 以外のバージョン管理ツールは対象外です。
- 実機の nvm-windows 1.2.2 では、パッケージの同期、`-WhatIf`、失敗時の継続、npmrc のコピー、corepack の再適用、
  `-SyncNpmVersion` を確認済みです（BL-008・BL-013）。`scripts\install.ps1`・`scripts\uninstall.ps1` も、
  PowerShell 7.7.1 と 5.1 で自動読み込み、非上書き、`-Force` による置き換え、`-WhatIf`、解除を確認済みです（BL-017）。
  単体テストは nvm と npm をモックしています。

> このリポジトリの `CLAUDE.md`・`rules/`・`.claude/`・`.github/`・`templates/`・`docs/guidelines/` などは、
> リポジトリを開発するための規約・設定で、モジュールの利用には不要です。ライセンス（MIT）は、これらを含むリポジトリ全体に適用されます。

## 前提

- nvm-windows がインストール済みで、`nvm` コマンドが PATH で解決できること。`nvmsync install` は `nvm` コマンドが無いと
  「nvm コマンドが見つかりません」で止まります。
- `Sync-NvmPackage` と `Get-NvmGlobalPackage` は `nvm` コマンドを呼ばず、環境変数 `NVM_HOME` または `-Root` で指す
  ディレクトリがあれば動きます（どちらも無いときだけ `nvm root` を呼びます）。ただし同期先には `node.exe` と npm が必要です。
- Windows PowerShell 5.1 以上。

### 既知の制約（未確認の項目）

次は実機で未確認です。ユーザー判断により BACKLOG の管理対象から外しており、実機で問題に気づいたときに起票します。

- `install.ps1` の既定のジャンクション配置で、実際の `git pull` による更新が反映されること
- `-Force` による置き換えで、復元に失敗したとき・退避の削除に失敗したときの警告表示
- `MyDocuments` が OneDrive などでリダイレクトされた環境での配置先

## 導入

### 推奨: install.ps1 で自動読み込みにする

リポジトリを取得し、`scripts\install.ps1` を実行します。モジュールが利用者単位の Modules ディレクトリへ配置され、
以後は `Import-Module` なしで `nvmsync` を打つだけで自動的に読み込まれます（新しいセッションから有効）。
管理者権限は不要です。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File <リポジトリのパス>\scripts\install.ps1
```

- 配置先は `Documents\WindowsPowerShell\Modules\NvmPackageSync`（`pwsh` がある環境、または
  `Documents\PowerShell\Modules` が既にある環境では `Documents\PowerShell\Modules\NvmPackageSync` も）です。
- 既定はリポジトリの `src\NvmPackageSync` へのジャンクションで、`git pull` による更新がそのまま反映されます。
  リポジトリを移動・削除するとリンクが切れます。独立したコピーにするには `-Copy` を付けます
  （コピー版の更新は `-Force -Copy` での再実行が必要です）。
- 既にインストールされている場合は上書きせず警告します。置き換えるには `-Force` を付けます。
  置き換えは旧版を退避してから配置し、失敗したときは旧版へ戻します。戻せなかった場合は退避先のパスを警告します
  （配置に成功しても退避を削除できなければ、同じく警告して続行します）。`NvmPackageSync.psd1` が無いディレクトリや通常ファイルは
  `-Force` でも置き換えません（`Skipped`）。リンク先に psd1 があるジャンクションを `-Force` で置き換えると、リンクだけが
  差し替わりリンク先は残ります。
- `-WhatIf` を付けると何も変更せず、配置の予定だけを表示します。
- 取り除くには `scripts\uninstall.ps1`（`-WhatIf` 対応）を実行します。ジャンクションはリンクだけを削除し、
  リポジトリ側のファイルは消えません。

### 代替: 手動で読み込む

自動読み込みにせず、必要なセッションだけで読み込む場合は次のとおりです。

```powershell
Import-Module <リポジトリのパス>\src\NvmPackageSync\NvmPackageSync.psd1
```

毎回読み込むには、PowerShell のプロファイル（`$PROFILE`）へ同じ行を追記します。

```powershell
Add-Content -Path $PROFILE -Value 'Import-Module <リポジトリのパス>\src\NvmPackageSync\NvmPackageSync.psd1'
```

`$PROFILE` が存在しない場合は、先に `New-Item -ItemType File -Path $PROFILE -Force` で作成してください。

nvm のルートは環境変数 `NVM_HOME` を優先し、無ければ `nvm root` の出力から解決します。

## 使い方

### nvmsync install

`nvm install` を実行し、成功した場合だけパッケージを同期します（`Invoke-NvmSync` のエイリアス）。

```powershell
# 現在のバージョン（nvm current）から 20.11.0 へ同期する
nvmsync install 20.11.0

# 同期元を指定する
nvmsync install 20.11.0 -From 18.19.0

# 実行内容だけを確認する（nvm install も実行しない）
nvmsync install 20.11.0 -WhatIf
```

- バージョンは `x.y.z` 形式で指定します（先頭の `v` は可。`lts` などは不可）。
- 同期元の既定は `nvm current` の出力です。判定できない場合は `-From` を指定してください。
- `nvm install` が失敗した場合は同期せずエラーになります。

### Sync-NvmPackage

インストール済みの2つのバージョン間で同期します。

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -WhatIf
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -Exclude yarn, pnpm
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -PreserveVersion
```

- `-WhatIf` はドライランで、npm を実行しません。
- `-Exclude` は除外するパッケージ名を追加します（大文字小文字を区別しません）。
- `-PreserveVersion` を付けると `name@version` で入れます。既定はパッケージ名のみ（最新版）です。
- 同期先に同名が導入済みのパッケージと、`npm link` 由来のリンクは同期しません。
- From と To が同じ、またはどちらかが未インストールの場合はエラーです。
- パッケージごとに `Name`・`Version`・`Status`（`Installed` / `Skipped` / `Excluded` / `Failed` / `WhatIf`）・
  `Message`・`Kind`（パッケージは `Package`）を出力します。1件が失敗しても残りを処理し、件数の要約を表示します。
  失敗が1件以上あるとエラーで知らせます（設定の同期＝npmrc・corepack・npm 追従の失敗は別のエラーで知らせます）。

### グローバル npmrc のコピー

同期元に `<nvm のルート>\v<バージョン>\etc\npmrc`（グローバル npmrc）があれば、パッケージの同期の後に
同期先の同じ位置へコピーします（`Kind` は `Npmrc`、`Name` は `npmrc`）。

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -SkipNpmrc
nvmsync install 20.11.0 -SkipNpmrc
```

- 同期先に npmrc が既にあれば上書きせず `Skipped` にします。同期元に無ければ何も出力しません。
- `-WhatIf` ではコピーせず `WhatIf` を返します。`-SkipNpmrc` でコピー自体を行いません。
- npmrc には認証情報が含まれ得るため、内容は読まず・表示せずにファイル単位でコピーします。
  コピーに失敗すると `Failed`（理由つき）になり、設定の同期の失敗としてエラーで知らせます。

### corepack enable の再適用

同期元の直下に `yarn.cmd`・`pnpm.cmd` があり、同名のグローバルパッケージが同期元の `node_modules` に無い
（npm で入れたものではない）場合に corepack 由来とみなし、同期先の corepack で検出した名前だけを有効化します
（`corepack enable --install-directory <同期先> yarn pnpm` 相当。`Kind` は `Corepack`、`Name` は `corepack`）。

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -SkipCorepack
nvmsync install 20.11.0 -SkipCorepack
```

- 管理者権限は不要で、書き込み先は同期先のディレクトリに限ります（`nvm use` も不要）。
- 同期元にシムが無ければ何も出力しません。同期先に corepack が同梱されていない場合（Node.js v25 以降）は
  失敗ではなく `Skipped` です。
- `-WhatIf` では実行せず `WhatIf` を返します。非0終了・起動の例外は `Failed`（理由つき）です。
- `-SkipCorepack` で無効化します。

### npm 自体のバージョン追従（オプション）

`-SyncNpmVersion` を指定したときだけ、同期元の npm のバージョン（`node_modules\npm\package.json` の `version`）を読み、
同期先の npm と異なれば同期先へ `npm install -g npm@<同期元のバージョン>` を実行します（`Kind` は `NpmVersion`、`Name` は `npm`）。
既定は無効です。パッケージの同期・npmrc・corepack の処理の後に実行します。

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -SyncNpmVersion
nvmsync install 20.11.0 -SyncNpmVersion
```

- 同じバージョンなら `Skipped`、`-WhatIf` では実行せず `WhatIf` を返します。
- 非0終了・起動の例外・同期元の version が読めない・形式不正のときは `Failed`（理由つき）です。
- 同期元の npm が同期先に同梱のものより古い場合も、指定どおり入れます。
- npm レジストリへの接続は、パッケージの `npm install -g` と同じです。

### Get-NvmGlobalPackage

指定バージョンのグローバルパッケージを、`node_modules` の走査で一覧します（npm は起動しません）。

```powershell
Get-NvmGlobalPackage -Version 18.19.0
```

`Name`・`Version`・`IsLink`・`Path` を返します。`npm link` 由来のリンクは `IsLink` が `True` です。

## 既定の除外対象

`npm` と `corepack` は同期しません（Node.js に同梱されるため）。`-Exclude` で追加できます。

## nvm use を自動実行しない理由

nvm-windows の `nvm use` はシンボリックリンクの作成に管理者権限を要し、UAC の確認を伴います。
そのため `nvmsync` は `nvm use` を実行しません。同期先の npm はパスを指定して直接起動するので、
切り替え前でも同期できます。切り替えは利用者が明示的に実行してください。

## テストの実行

Pester 3.4 を使います。実環境の nvm・npm・ネットワークは使いません。

```powershell
Invoke-Pester -Path tests -EnableExit
```

構文検査は次のとおりです。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check-powershell-syntax.ps1
```

## ライセンス

MIT License です。全文は [LICENSE](LICENSE) を参照してください。

## サポート・脆弱性の報告

不具合や要望は GitHub の Issue へ書いてください。脆弱性は公開の Issue に書かず、
[SECURITY.md](SECURITY.md) の手順（Private vulnerability reporting）で報告してください。
