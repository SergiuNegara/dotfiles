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
| NVM is missing | Check the absolute `NVM_DIR` and readable `nvm.sh` before the loader. Enable `--config` for detection. The `--nvm` step installs NVM separately. |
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

1. Find the run you want. Read its manifest and inspect the current files.
   Substitute the actual directory name for `RUN_DIRECTORY`.

   ```sh
   ls -lt "$HOME/.local/state/dotfiles/backups"
   backup="$HOME/.local/state/dotfiles/backups/RUN_DIRECTORY"
   cat "$backup/manifest"
   ```

2. To restore an entry, preserve the current version first. This macOS
   example restores `.zshrc`. For another entry, set `entry` to its exact
   relative path from the manifest. Run it only after checking that the
   parent is still your own directory. The commands stop if the saved
   version is missing or the holding path is taken.

   ```sh
   entry=.zshrc
   current="$HOME/$entry"
   saved="$backup/$entry"
   held="$current.before-restore"
   if { [ -f "$saved" ] || [ -L "$saved" ]; } &&
      [ ! -e "$held" ] && [ ! -L "$held" ] &&
      { [ -f "$current" ] || [ -L "$current" ]; }; then
       mv -n "$current" "$held" &&
       [ ! -e "$current" ] && [ ! -L "$current" ] &&
       cp -pPR "$saved" "$current"
   fi
   ```

3. Inspect the result before opening a new terminal. Your prior version is
   still beside the restored file with the `.before-restore` suffix. If you
   changed the startup file since installing, consider removing only the
   marked block in an editor to retain those newer edits.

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
