# Troubleshooting and recovery

## Check the installation

Run the check with the same steps you selected. For example, to verify the
linked core and VS Code modules plus the startup hook, run the following.

```sh
./bootstrap.sh --check --config --zshrc --vscode
ls -l "$HOME/.config/zsh" "$HOME/.config/zsh/modules"
```

In a **new interactive Zsh session**, check the commands you enabled.

```zsh
whence -w mkcd ll nvm code
print -l -- $path
```

| Symptom | What to check |
| --- | --- |
| Modules do not load | Confirm the [hook](installation.md#manual-hook) runs after Oh My Zsh, before any early `return`, in the active startup file. Check `ZDOTDIR` and the link to `init.zsh`. |
| Bootstrap reports a conflict | Inspect the named path and its owner. Leave managed files and directories in place. Remove that step from your selection or use the approved manual hook. |
| Duplicate or edited markers | Review the file in an editor. Keep a single intact block or keep your manual loader and omit `--zshrc`. |
| NVM is missing | Check the absolute `NVM_DIR` in `local.early.zsh` and the readable `nvm.sh`. Enable `--config` for detection. The `--nvm` step installs NVM separately. |
| A script cannot find Node | Compare `nvm version default` with `/bin/sh -c 'node --version'`. Check that the version is installed and the script inherits the shell's PATH. See [Node startup](customization.md#node-startup). |
| `code` is missing | Verify the app location and the `60-vscode.zsh` link. A CLI already on PATH takes precedence. |
| Plugin is missing | Confirm you selected its step, the matching module is linked and the shell is interactive. A plugin already loaded by Oh My Zsh is left alone. |
| Git is unavailable or a download fails | Use the offline core steps. Check the approved Git installation and network availability before retrying the affected step. |

## What happens on failure

The installer checks for conflicts across all selected steps before applying
changes. Each file is prepared beside its destination, then published by
rename. The run stops on an installation error. Previously completed steps
remain in place. Review the output and rerun the same selection after resolving
the problem. The installer never resets an existing dependency checkout.

## Restore a backup

Before replacing an existing file or symlink, the installer copies it into a
private directory under `~/.local/state/dotfiles/backups/`. It prints the
directory for that run. The `manifest` lists the paths relative to your home,
one per line. A link is backed up as a link. An existing `.zshrc` backup can
contain private settings, so keep backups local. New files and unchanged
files have no backup entry.

Find the run you want. Replace `RUN_DIRECTORY` with its basename, for
example `20260101_123456.abcdefgh`. Review the manifest and preview first.

```sh
ls -lt "$HOME/.local/state/dotfiles/backups"
run=RUN_DIRECTORY
cat "$HOME/.local/state/dotfiles/backups/$run/manifest"
./bootstrap.sh --dry-run --restore "$run"
./bootstrap.sh --restore "$run"
```

Restore validates every path before writing. It restores the entire recorded
file or symlink, including any original startup file. Changes made after that
snapshot are displaced. Each replaced entry is saved in a **new** run, so
you can reverse those replacements with another restore. Repeating a restore
skips matching contents. New files absent from the old manifest, installed
dependencies, the saved step selection and local overrides are left alone.

If you want to retain newer edits to `.zshrc`, remove only the marked
hook in your editor instead of restoring the whole startup file.

### Clean up removed modules

Run `./bootstrap.sh --dry-run --prune` to review broken numbered links
that point to the matching deleted file in **this checkout**. Apply with
`./bootstrap.sh --prune`. The installer saves the links before unlinking
them. It ignores live links, local overrides and links to other checkouts.
Recovery operations never trigger download or install steps.

## Remove or disable components

- For one optional module, inspect its link with `ls -l`. Once you confirm
  it points to this checkout, remove that link only. For example, use
  `unlink "$HOME/.config/zsh/modules/60-vscode.zsh"` to disable VS Code
  discovery. A future `--vscode` run will recreate it.
- To stop all loading, remove the managed block in your startup file or
  restore the original startup file. For a newly created startup file,
  review its contents and preserve any changes you want to keep.
- Inspect the remaining links and unlink only those owned by this checkout.
  Restore any displaced files from the manifest. Leave `local.zsh` and
  unrelated files alone. Do this before moving or deleting the checkout.
- Installed dependencies are independent. Keep any tools still in use,
  especially NVM directories that may contain installed Node versions.
