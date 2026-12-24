# NvmPackageSync

[日本語](README.md)

A PowerShell module that syncs global npm packages to a new version. When you install another version of Node.js
with `nvm install` on nvm-windows, it installs the global npm packages of the original version into the new version.

What it does:

- `nvmsync install <version>` runs `nvm install` and, only if it succeeds, installs the global npm packages of the
  original version into the new version.
- It can also copy the global npmrc, reapply corepack (yarn and pnpm), and make npm itself follow the source version
  (optional).
- `-WhatIf` shows what would be done without changing anything.

## Requirements

- Windows PowerShell 5.1 or later
- nvm-windows is installed and the `nvm` command can be resolved from PATH. `nvmsync install` stops with
  "nvm コマンドが見つかりません" (nvm command not found; the message is in Japanese) if the `nvm` command is missing.
  nvm-sh, fnm, Volta, and other tools that are not nvm-windows are not supported.
- `Sync-NvmPackage` and `Get-NvmGlobalPackage` do not call the `nvm` command. They work as long as the directory
  pointed to by the `NVM_HOME` environment variable or `-Root` exists (`nvm root` is called only when neither is
  given). The target version still needs `node.exe` and npm.
- Administrator rights are not required.

## Installation

Install from the zip distributed on GitHub Releases.

1. Download the zip (Source code (zip)) of the version you want from
   [Releases](https://github.com/filderschoice/sync-nvmp/releases).
2. Before extracting, unblock the downloaded zip (files downloaded through a browser are marked with their origin).

   ```powershell
   Unblock-File <path to the downloaded zip>
   ```

3. Extract the zip to any folder.
4. Run `scripts\install.ps1` in the extracted folder with `-Copy`.

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File <extracted folder>\scripts\install.ps1 -Copy
   ```

5. Open a new PowerShell. `nvmsync` is available without `Import-Module`.

`-Copy` copies the module into the per-user Modules directory. It keeps working even if you delete the extracted
folder after installing.

- The module is placed in `Documents\WindowsPowerShell\Modules\NvmPackageSync`. If `pwsh` is present, or
  `Documents\PowerShell\Modules` already exists, it is also placed in `Documents\PowerShell\Modules\NvmPackageSync`.
- If it is already installed, it is not overwritten and a warning is shown (see "Update and uninstall" below
  for updating).
- With `-WhatIf`, nothing is changed and only the planned placement is shown.
- If the module files (`psd1` and `psm1`) still carry the mark of files obtained from the internet, a warning with the
  command to remove it is shown. Only when `-Unblock` is specified, the mark is removed from those files at the
  destination (also when already installed and the result is `Skipped`). With the junction placement (without `-Copy`),
  the files it points to (in the extracted folder) are rewritten. Other files and the execution policy are not changed.
  `-Unblock` is available in 0.1.1 and later.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File <extracted folder>\scripts\install.ps1 -Copy -WhatIf
```

### If loading fails with "is not digitally signed"

If running `nvmsync` or `Sync-NvmPackage` fails because the `psm1` is not digitally signed and cannot be loaded, the
mark of the downloaded files remains at the destination and the `RemoteSigned` execution policy is blocking it.
Run the following to remove the mark, then open a new PowerShell.

```powershell
$docs = [Environment]::GetFolderPath('MyDocuments')
foreach ($dir in 'WindowsPowerShell', 'PowerShell') {
    foreach ($file in 'NvmPackageSync.psd1', 'NvmPackageSync.psm1') {
        $path = "$docs\$dir\Modules\NvmPackageSync\$file"
        if (Test-Path -LiteralPath $path) { Unblock-File -LiteralPath $path }
    }
}
```

With a junction placement, this command rewrites the files it points to (the extracted folder or the repository).

You can also remove the mark by running `install.ps1` in the extracted folder with `-Unblock` (this works even if the
module is already installed).

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File <extracted folder>\scripts\install.ps1 -Copy -Unblock
```

This module is not signed, so under the `AllSigned` execution policy it cannot be loaded even after removing the mark.
If the execution policy is restricted by Group Policy, this procedure does not solve it either.

## Usage

`nvmsync install` is the basic command. The options are as follows.

| Option | Applies to | Description |
| --- | --- | --- |
| `-From <version>` | `nvmsync install`, `Sync-NvmPackage` | Specifies the source version. The default for `nvmsync install` is `nvm current` |
| `-WhatIf` | All | Shows what would be done without changing anything |
| `-Exclude <name>` | Sync | Adds package names that are not synced |
| `-PreserveVersion` | Sync | Installs as `name@version` (the default is the latest version) |
| `-SkipNpmrc` | Sync | Does not copy the global npmrc |
| `-SkipCorepack` | Sync | Does not reapply corepack |
| `-SyncNpmVersion` | Sync | Makes npm of the target version match the source version of npm (disabled by default) |

### nvmsync install

Runs `nvm install` and syncs packages only if it succeeds (an alias of `Invoke-NvmSync`).

```powershell
# Sync from the current version (nvm current) to 20.11.0
nvmsync install 20.11.0

# Specify the source version
nvmsync install 20.11.0 -From 18.19.0

# Only check what would be done (nvm install is not run either)
nvmsync install 20.11.0 -WhatIf
```

- Specify the version in `x.y.z` form (a leading `v` is allowed; `lts` and the like are not).
- The default source is the output of `nvm current`. If it cannot be determined, specify `-From`.
- If `nvm install` fails, nothing is synced and an error is raised.

### Sync-NvmPackage

Syncs between two installed versions.

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -WhatIf
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -Exclude yarn, pnpm
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -PreserveVersion
```

- `-WhatIf` is a dry run and does not run npm.
- `-Exclude` adds package names to exclude (case-insensitive).
- With `-PreserveVersion`, packages are installed as `name@version`. The default is the package name only
  (the latest version).
- Packages already installed in the target version under the same name, and links created by `npm link`, are not synced.
- It is an error if From and To are the same, or if either is not installed.
- For each package it outputs `Name`, `Version`, `Status` (`Installed` / `Skipped` / `Excluded` / `Failed` /
  `WhatIf`), `Message`, and `Kind` (`Package` for packages). If one package fails, the rest are still processed and a
  summary of the counts is shown. If one or more fail, an error is raised (failures of the settings sync, that is,
  npmrc, corepack, and following the npm version, are reported by a separate error).

### Copying the global npmrc

If the source has `<nvm root>\v<version>\etc\npmrc` (the global npmrc), it is copied to the same location in the
target after the packages are synced (`Kind` is `Npmrc`, `Name` is `npmrc`).

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -SkipNpmrc
nvmsync install 20.11.0 -SkipNpmrc
```

- If the target already has an npmrc, it is not overwritten and the result is `Skipped`. If the source has none,
  nothing is output.
- With `-WhatIf`, nothing is copied and `WhatIf` is returned. `-SkipNpmrc` skips the copy itself.
- An npmrc may contain credentials, so it is copied as a file without reading or displaying its contents.
  If the copy fails, the result is `Failed` (with a reason) and an error is raised as a failure of the settings sync.

### Reapplying corepack enable

If `yarn.cmd` and `pnpm.cmd` exist directly under the source, and no global package of the same name exists in the
source's `node_modules` (that is, it was not installed with npm), they are regarded as coming from corepack, and only
the detected names are enabled with the corepack of the target (equivalent to
`corepack enable --install-directory <target> yarn pnpm`; `Kind` is `Corepack`, `Name` is `corepack`).

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -SkipCorepack
nvmsync install 20.11.0 -SkipCorepack
```

- Administrator rights are not required, and writes are limited to the target directory (`nvm use` is not needed
  either).
- If the source has no shims, nothing is output. If the target does not bundle corepack (Node.js v25 and later),
  the result is `Skipped`, not a failure.
- With `-WhatIf`, nothing is run and `WhatIf` is returned. A non-zero exit or an exception on launch is `Failed`
  (with a reason).
- `-SkipCorepack` disables it.

### Following the npm version itself (optional)

Only when `-SyncNpmVersion` is specified, it reads the npm version of the source (`version` in
`node_modules\npm\package.json`) and, if it differs from npm of the target, runs
`npm install -g npm@<source version>` for the target (`Kind` is `NpmVersion`, `Name` is `npm`).
It is disabled by default. It runs after the package sync, npmrc, and corepack steps.

```powershell
Sync-NvmPackage -From 18.19.0 -To 20.11.0 -SyncNpmVersion
nvmsync install 20.11.0 -SyncNpmVersion
```

- If the versions are the same, the result is `Skipped`. With `-WhatIf`, nothing is run and `WhatIf` is returned.
- A non-zero exit, an exception on launch, an unreadable source version, or an invalid format is `Failed`
  (with a reason).
- Even if npm of the source is older than the one bundled with the target, it is installed as specified.
- The connection to the npm registry is the same as for the `npm install -g` of packages.

### Get-NvmGlobalPackage

Lists the global packages of the specified version by scanning `node_modules` (npm is not started).

```powershell
Get-NvmGlobalPackage -Version 18.19.0
```

It returns `Name`, `Version`, `IsLink`, and `Path`. Links created by `npm link` have `IsLink` set to `True`.

### Packages excluded by default

`npm` and `corepack` are not synced (because they are bundled with Node.js). You can add more with `-Exclude`.

### Why nvm use is not run automatically

`nvm use` of nvm-windows needs administrator rights to create a symbolic link and involves a UAC prompt.
For this reason `nvmsync` does not run `nvm use`. npm of the target is started directly by specifying its path, so
syncing works even before switching. Switch versions explicitly yourself.

## Update and uninstall

### Update

Download and extract the zip of the new version in the same way, and run `install.ps1` again with `-Force -Copy`.
If you forget `-Copy`, it is replaced by a junction to the extracted folder.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File <extracted folder>\scripts\install.ps1 -Copy -Force
```

The replacement moves the old version aside before placing the new one, and restores the old version if it fails.
If it cannot be restored, the path of the moved-aside copy is shown as a warning (if the placement succeeds but the
moved-aside copy cannot be deleted, a warning is likewise shown and processing continues). A directory without
`NvmPackageSync.psd1` and a regular file are not replaced even with `-Force` (`Skipped`).

### Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File <extracted folder>\scripts\uninstall.ps1
```

With `-WhatIf`, nothing is changed and only the plan is shown. If it was placed as a junction, only the link is
removed and the files it points to are not deleted.

## For developers

This section is for using the module from a `git clone`d repository.

- Running `scripts\install.ps1` without `-Copy` places a junction to `src\NvmPackageSync` of the repository.
  Updates by `git pull` are reflected as they are. Moving or deleting the repository breaks the link.
- To load it only in the sessions where you need it, without automatic loading, run the following.

  ```powershell
  Import-Module <repository path>\src\NvmPackageSync\NvmPackageSync.psd1
  ```

  To load it every time, append the same line to `$PROFILE` (if `$PROFILE` does not exist, first create it with
  `New-Item -ItemType File -Path $PROFILE -Force`).
- The nvm root is taken from the `NVM_HOME` environment variable first, and otherwise resolved from the output of
  `nvm root`.
- Tests use Pester 3.4 and do not use the real nvm, npm, or network.

  ```powershell
  Invoke-Pester -Path tests -EnableExit
  ```

- The syntax check is as follows.

  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check-powershell-syntax.ps1
  ```

- `CLAUDE.md`, `rules/`, `.claude/`, `.github/`, `templates/`, `docs/guidelines/`, and similar files are conventions
  and settings for developing this repository and are not needed to use the module. The license (MIT) applies to the
  whole repository, including them.

## Verification status and known limitations

- It has been verified only with nvm-windows 1.2.2.
- On a real machine with nvm-windows 1.2.2, package sync, `-WhatIf`, continuing after a failure, copying npmrc,
  reapplying corepack, and `-SyncNpmVersion` have been verified.
- `install.ps1` and `uninstall.ps1` have been verified with PowerShell 7.7.1 and Windows PowerShell 5.1 for automatic
  loading, not overwriting, replacement with `-Force`, `-WhatIf`, and removal.
- The unit tests mock nvm and npm.
- The following have not been verified on a real machine.
  - That an update by an actual `git pull` is reflected with the junction placement
  - The warning shown when restoring fails, or when deleting the moved-aside copy fails, during replacement with
    `-Force`
  - The placement location in an environment where `MyDocuments` is redirected, for example to OneDrive
- Syncing in the reverse direction (the old version is newer than the new version) is outside the scope of
  verification.

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for the full text.

## Support and reporting vulnerabilities

Please report bugs and requests as a GitHub Issue. Do not report vulnerabilities in a public Issue; follow the
procedure (Private vulnerability reporting) in [SECURITY.md](SECURITY.md). SECURITY.md is written in Japanese.
