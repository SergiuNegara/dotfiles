# macOS dotfiles

A small Zsh setup for personal and managed Apple Silicon Macs. Choose which
steps to run. The core setup works offline with the Bash and Zsh that ship
with macOS. It requires no administrator access, package manager, or changes
to system settings.

## Start here

Keep this checkout in a permanent user-owned directory. The installer creates
absolute links to its files. Run these commands from the repository root.

```sh
./bootstrap.sh                    # Preview saved steps or the initial core steps
./bootstrap.sh --config --zshrc   # Apply them after reviewing the preview
./bootstrap.sh --check            # Verify all saved steps
```

Open a new terminal window. Your existing Oh My Zsh theme, plugins, comments
and other settings stay in `~/.zshrc`. The installer appends one guarded
block that sources `~/.config/zsh/init.zsh`. If you already have NVM, the
core modules [put Node on PATH](docs/customization.md#node-startup) so Git
hooks and scripts work immediately, usually without loading NVM until needed.

**On a managed Mac**, start with `./bootstrap.sh --dry-run --config`.
Use `--config` alone if another tool owns your startup file. See the
[manual hook and managed Mac instructions](docs/installation.md#managed-macs)
before enabling the loader. Skip any download steps you don't need.

## Choose optional steps

| Command | Effect |
| --- | --- |
| `./bootstrap.sh --saved` | Apply the saved selection again, for example after moving the checkout. |
| `./bootstrap.sh --interactive` | Choose each step at a prompt. Enter skips it. |
| `./bootstrap.sh --vscode` | Enable the bundled VS Code CLI if the app is present. |
| `./bootstrap.sh --oh-my-zsh` | Reuse or install the framework. Startup file changes require `--zshrc`. |
| `./bootstrap.sh --nvm` | Reuse or install NVM. |
| `./bootstrap.sh --autosuggestions` | Reuse or install the plugin and enable its module. |
| `./bootstrap.sh --syntax-highlighting` | Reuse or install the plugin and enable its module. |
| `./bootstrap.sh --dry-run --all` | Preview every step, including downloads. |
| `./bootstrap.sh --dry-run --restore RUN` | Preview restoring a backup by its directory name. |
| `./bootstrap.sh --dry-run --prune` | Preview cleanup of broken links to deleted modules. |
| `./bootstrap.sh --help` | List flags and defaults. |

**Explicit step flags apply changes.** Use `--dry-run` with any selection
to preview it. Only the framework, NVM and plugin steps can download code.
`--all` selects all of them. Use `--check` to verify all saved steps or
supply explicit flags for a narrower check. Neither mode writes or downloads.

## How the files fit together

- `bootstrap.sh` selects and validates steps. `lib/` handles file operations
  and Git downloads. `steps/` contains each installer.
- `config/zsh/init.zsh` reads [local.early.zsh](config/zsh/local.early.zsh.example)
  before the numbered modules, then `local.zsh` before the late plugins.
- Both optional files live in `~/.config/zsh/`. The installer never
  replaces them. See the [commented example](config/zsh/local.zsh.example) and
  [PATH precedence options](docs/customization.md#path-precedence).
  [History, completion, pnpm and project Node switching](docs/customization.md#optional-shell-features)
  can be enabled independently.
- Replacements are backed up under `~/.local/state/dotfiles/backups/`.
  A clean rerun creates no backup.

## Guides and tests

- [Installation, existing shells and optional dependencies](docs/installation.md)
- [Custom modules, overrides and updates](docs/customization.md)
- [Troubleshooting, rollback and removal](docs/troubleshooting.md)

Run `./tests/run.sh` from a checkout with Git available. The offline suite
checks syntax, exercises the installer in temporary homes, restores backups,
tests pinned checkouts against a local Git repository, and loads the modules
in isolated Zsh sessions. The suite runs ShellCheck when available.
Run `./tests/lint.sh` to require ShellCheck. The [macOS CI workflow](.github/workflows/test.yml)
runs both on pull requests and pushes to `main` using a hosted runner.
