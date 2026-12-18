# Installation

## Choose a location and a set of steps

Keep the repository in a stable path you own, for example `~/projects/dotfiles`.
If you have an archive, extract it there. If you have a Git remote, clone it
there. All examples below run from the directory containing `bootstrap.sh`.
Do not source the installer into your shell.

```sh
cd ~/projects/dotfiles
./bootstrap.sh --dry-run --config --zshrc --vscode
./bootstrap.sh --config --zshrc --vscode
./bootstrap.sh --check --config --zshrc --vscode
```

This example links the core modules, integrates the loader and enables VS Code
discovery. It works offline and leaves your login shell, system directories,
security settings and package managers alone. If the app is missing, the
module stays dormant.

`--config` links files individually. Unrelated files in `~/.config/zsh/`
stay in place. A new `~/.zshrc` gets a small guarded Oh My Zsh setup with
the `robbyrussell` theme and `git` plugin. It works without the framework too.
This new stub leaves framework updates to you by disabling Oh My Zsh's
automatic update check. Existing startup files keep their own update settings.

For an existing `~/.zshrc` the only automated edit is the
[loader block](#manual-hook). If the file doesn't already start Oh My Zsh,
`--oh-my-zsh` installs the framework without inserting another framework
setup. To opt in, place the following before the loader after reviewing
your file. Keep your preferred theme and plugins.

```zsh
export ZSH="${ZSH:-$HOME/.oh-my-zsh}"
if [[ -r "$ZSH/oh-my-zsh.sh" ]]; then
    ZSH_THEME="robbyrussell"
    plugins=(git)
    source "$ZSH/oh-my-zsh.sh"
fi
```

Use only one framework initialization. Open a new Zsh session to test it.

## Managed Macs

Start with the minimal selection permitted by the device's owner.

```sh
./bootstrap.sh --dry-run --config
./bootstrap.sh --config
./bootstrap.sh --check --config
```

These steps link the configuration without editing a startup file. Use
the approved user startup extension to load it. If startup files are
centrally managed, leave them unchanged. If you cannot use the hook, the
linked files have no effect on new shells.

New directories created by the installer are private to your account
(`umask 077`, normally mode `700`). Existing directory permissions are left
alone. If a module step would have no loader, the bootstrap warns you and
leaves `--config` optional.

The installer declines to edit a symlinked startup file or a startup file
it cannot safely manage. A nonstandard exported `ZDOTDIR` also blocks
`--zshrc`. If your shell sets `ZDOTDIR` without exporting it, omit
`--zshrc` yourself. The installer refuses to write through symlinked parent
directories. Keep externally managed paths intact.

## Manual hook

Use this block once at the end of the permitted interactive startup file.
It is the same block the installer appends. Put configuration for Oh My Zsh
before it. Keep the marker lines intact for `--check --zshrc`.

```zsh
# >>> dotfiles >>>
if [[ -r "$HOME/.config/zsh/init.zsh" ]]; then
    source "$HOME/.config/zsh/init.zsh"
fi
# <<< dotfiles <<<
```

If another file already sources the loader, omit `--zshrc` and use
`--check --config`. The bootstrap never executes your startup files.

## Optional dependencies

Choose only what you want to add. Core modules and the loader must be active
for linked optional modules to run. The download steps require Git and access
to the public upstream repositories when a dependency is missing.

```sh
./bootstrap.sh --dry-run --oh-my-zsh --nvm --autosuggestions --syntax-highlighting
./bootstrap.sh --oh-my-zsh --nvm --autosuggestions --syntax-highlighting
```

For a new personal machine, you can preview `./bootstrap.sh --dry-run --all`
and then run `./bootstrap.sh --all` to include the core steps and VS Code.

| Component | New install location | Pinned upstream revision |
| --- | --- | --- |
| Oh My Zsh | `~/.oh-my-zsh` | [00c1411](https://github.com/ohmyzsh/ohmyzsh/commit/00c141115932577ef6b619e18e9238bf3ffdb283) |
| NVM | `~/.nvm` | [v0.42.0](https://github.com/nvm-sh/nvm/commit/2c3c81460220c3164d991cfcd68f130dc85e25e2) |
| zsh-autosuggestions | `~/.local/share/dotfiles/plugins/zsh-autosuggestions` | [v0.7.1](https://github.com/zsh-users/zsh-autosuggestions/commit/e52ee8ca55bcc56a17c828767a3f98f22a68d4eb) |
| zsh-syntax-highlighting | `~/.local/share/dotfiles/plugins/zsh-syntax-highlighting` | [0.8.0](https://github.com/zsh-users/zsh-syntax-highlighting/commit/db085e4661f6aafd24e5acb5b2e17e4dd5dddf3e) |

New downloads use HTTPS and a private staging directory. A partial Git
clone keeps commit history and fetches file contents as needed. Viewing older
file revisions may require network access. The installer checks
the commit and required file before moving the checkout into place. It never
runs the upstream installers. An existing readable installation is reused
at its current revision. A partial installation is left for you to inspect.

- `ZSH` and `NVM_DIR` can select other absolute paths. Export the variables in
  the environment running the bootstrap. For shell startup, set `ZSH` before
  Oh My Zsh and `NVM_DIR` in `~/.config/zsh/local.early.zsh`. The bootstrap
  never sources either override file. New installs must be under your home.
  `--nvm` does not install Node
  versions. See the [NVM usage guide](https://github.com/nvm-sh/nvm#usage).
- Each plugin is looked up in the Oh My Zsh custom plugins directory,
  the location above, `/opt/homebrew/share` and `/usr/local/share`, in that
  order. Loaded plugins are skipped. Use `ZSH_CUSTOM` before the hook for a
  custom absolute location. No Homebrew installation is required.
- The VS Code module keeps an existing `code` command. It otherwise looks for
  `Visual Studio Code.app` in `~/Applications` and `/Applications` and adds
  [the bundled CLI directory](https://code.visualstudio.com/docs/setup/mac#_launching-from-the-command-line)
  to this shell's PATH. No privileged link or app installation is needed.

## Command behavior

After a successful install, the bootstrap merges the selected step names into
`~/.local/state/dotfiles/selection`. It treats that file as data. A later
`--vscode` install keeps previous steps in the list. Remove a step's line
to stop tracking it. This does not uninstall anything.

Without step flags, `--dry-run` and `--check` use that list, falling back to
`--config --zshrc` on a fresh machine. No arguments always previews. Run
`./bootstrap.sh --saved` to apply the saved list, including any download
steps it contains. Explicit flags select only those steps for the current run.
When state cannot be saved, the installer warns you to use explicit flags.
Interactive mode asks about all
steps before applying any of them. It can be combined with a read-only
mode. Explicit step flags are coalesced and run in a fixed order with
`--zshrc` last.

Exit status `0` means success. `1` means a blocked step, an installation
failure, or pending changes in check mode. `2` indicates an invalid option
or combination. A preview checks paths and conflicts without testing remote
access. A successful check verifies selected files and links. Use a fresh
interactive shell to confirm that your particular startup sequence loads them.
