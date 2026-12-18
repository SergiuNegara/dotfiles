# Customization

## One Mac

After `--config`, create either or both optional files. The copy commands
leave existing files alone. Both files are private to the machine.

```sh
cp -n config/zsh/local.early.zsh.example "$HOME/.config/zsh/local.early.zsh"
cp -n config/zsh/local.zsh.example "$HOME/.config/zsh/local.zsh"
```

Use [local.early.zsh](../config/zsh/local.early.zsh.example) for settings
the modules read during startup, such as `NVM_DIR` and `DOTFILES_NVM_MODE`.
It runs after your framework but before module 00. Use `local.zsh` for
overrides and helpers that depend on those modules. For example, to use
a different editor and put a private tools directory first, use the following.

```zsh
export EDITOR=nano
export VISUAL="$EDITOR"
if [[ -d "$HOME/bin" ]]; then
    path=("$HOME/bin" "${path[@]}")
fi
```

These files live outside the checkout. Git also ignores `local.early.zsh`, `local.zsh`,
`*.local.zsh` and common local environment files. Keep credentials and
private machine details out of the repository, examples and tests.

## PATH precedence

The default, `append`, keeps the inherited order and adds any missing tool
directories at the end. This preserves command choices made by an existing
shell setup or a managed Mac.

To prefer local tools, add this line to `~/.config/zsh/local.zsh` and open a
new terminal window.

```zsh
dotfiles_path prepend
```

This puts `~/.local/bin`, `/opt/homebrew/bin` and `/opt/homebrew/sbin` first,
in that order. Only existing directories are included. An active NVM bin
directory already on PATH stays ahead of these tools so the selected Node
version wins. Repeated loads keep one copy of each directory.

To return to the default, remove the line or use `dotfiles_path append` in
a fresh session. Append mode leaves directories already on PATH in place.
Use `whence -a git node` to check which executables Zsh finds first.

## Node startup

By default, the shell makes Node available on PATH immediately and loads
the NVM function on the first `nvm` call. Git hooks, global CLIs and
`#!/usr/bin/env node` scripts launched from this shell can find Node without
warming up a wrapper. An independently launched GUI application still uses
its own environment. Standalone pnpm, Yarn and Corepack follow normal PATH
lookup. Existing shell functions and aliases stay in control.

The module respects an inherited active NVM version, otherwise it follows
local default aliases, including NVM's LTS aliases. Numeric defaults match
whole version components. For example, `22.1` selects the highest installed
`22.1.x`, and `22.11.1` selects only that patch. A `system` default leaves
PATH unchanged. If the default is absent, unsupported or unavailable, the
module runs NVM's normal initialization instead of guessing another version.
This fallback can take longer. The module does not install Node.

To always load the full NVM shell integration immediately, set the following
in `~/.config/zsh/local.early.zsh`. Existing settings before the loader in
`.zshrc` still work.

```zsh
DOTFILES_NVM_MODE=eager
```

## Optional shell features

Run `./bootstrap.sh --config` to link new modules after updating an older
checkout. Pick individual lines from this example for `~/.config/zsh/local.zsh`.
All four features are off until you enable them.

```zsh
dotfiles_history
dotfiles_completion
dotfiles_pnpm
dotfiles_auto_nvm
```

- **History** shares history between interactive shells, ignores repeated
  entries and commands starting with a space, and sets the history limits
  to at least 50,000 entries. It honors an existing history path or uses
  `~/.zsh_history`. Leave this disabled if sharing or retaining commands
  is unsuitable on the machine.
- **Completion** runs Zsh's `compinit` only if the framework has not
  provided `compdef`. Its ordinary permission checks remain enabled.
- **pnpm** appends an existing `PNPM_HOME` and its
  [global bin directory](https://pnpm.io/cli/setup) when present. The
  default location is `~/Library/pnpm`. The helper does not run a package
  installer or modify Corepack shims.
- **Project Node selection** activates an already installed version with
  `nvm use` when entering a project with a `.nvmrc` or starting a shell
  there. It reuses that version in subdirectories and requests NVM's
  default when leaving. A missing version produces a warning. Nothing
  is automatically installed. Enable only one directory switching hook.
  This can trigger lazy NVM initialization at startup inside a project.

## Shared setup

The shell sources `~/.config/zsh/init.zsh` once from `~/.zshrc`. The loader
discovers readable files named `NN-name.zsh` in `~/.config/zsh/modules/`,
where `NN` is exactly two digits. Within each group it sorts the complete
filenames in the C locale. Files run in the current shell.

| Order | Module or file | Default behavior |
| --- | --- | --- |
| Before 00 | `local.early.zsh` | Read machine-specific initialization settings, if present. |
| 10 | `environment` | Default `EDITOR` to `vi` and `VISUAL` to the editor when unset or empty. |
| 20 | `path` | Deduplicate PATH, keeping first occurrences. Append existing `~/.local/bin` and Apple Silicon Homebrew bin and sbin directories. |
| 30 | `aliases` | Add `ll` for `ls -lah` when the name is free. |
| 40 | `functions` | Add `mkcd DIRECTORY` to create and enter a directory when the name is free. |
| 50 | `nvm` | Expose Node on PATH and defer NVM when the default resolves locally. |
| 60 | `vscode` | Discover the CLI when enabled. |
| 70 | `preferences` | Define the history, completion and pnpm helpers. |
| 80 | `project-node` | Define the opt-in project version hook. |
| After 00–89 | `local.zsh` | Apply machine overrides, if present. |
| 90 | `autosuggestions` | Load the optional plugin in interactive shells. |
| 99 | `syntax-highlighting` | Load the optional plugin last in interactive shells. |

Set framework choices such as `ZSH_THEME` and `plugins` before Oh My Zsh in
`.zshrc`. Set variables used by earlier modules in `local.early.zsh`. The late local override can change aliases, PATH and preferences
but cannot retroactively initialize an earlier tool. When Oh My Zsh already
loads a plugin, its position is determined by Oh My Zsh.

## Add a module

For example, create `config/zsh/modules/45-projects.zsh` in this checkout.

```zsh
if [[ -d "$HOME/projects" ]]; then
    export PROJECTS_DIR="$HOME/projects"
fi
```

1. Choose a unique descriptive name. Use `00` through `89` for ordinary modules.
   Reserve late numbers for interactive plugins and keep syntax highlighting
   last, as recommended by
   [the plugin authors](https://github.com/zsh-users/zsh-syntax-highlighting#why-must-zsh-syntax-highlightingzsh-be-sourced-at-the-end-of-the-zshrc-file).
2. Run `./tests/run.sh` and review `./bootstrap.sh --dry-run --config`.
3. Run `./bootstrap.sh --config` to create the link. Open a new shell.
   Existing links reflect edits at the next startup without another install.

For an opt-in module with its own installer step, register its filename once
in `OPTIONAL_MODULES` in `steps/config.sh`. Use `NN-step-name.zsh` and call
`link_optional step-name` from its step. This keeps the module out of the
core install without requiring changes to the loader.

Only put trusted code in these locations. Existing numbered files in the
home module directory also run. Guard optional commands and avoid interactive
prompts, downloads and repeated PATH additions in modules.

## Update a checkout

Review changes before updating a linked checkout. When a Git upstream is
configured, `git pull --ff-only` updates your branch without creating a merge.
Run the tests and repeat your chosen flags with `--dry-run`, then apply them
to link any new files. If you move the checkout, preview
`./bootstrap.sh --dry-run --saved` from the new location, then run
`./bootstrap.sh --saved` to recreate the links. Broken links to removed modules are ignored.
Use [the cleanup preview](troubleshooting.md#clean-up-removed-modules) to
identify obsolete links to this checkout.

The pinned revisions in `steps/` apply only to fresh installations. Bootstrap
never upgrades or resets an existing tool. Review upstream changes and update
tools separately using the method that owns each installation. To change a pin
for future installs, update the full commit ID in the step, its upstream link
and the [installation table](installation.md#optional-dependencies) together.
