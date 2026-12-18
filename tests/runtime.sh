#!/bin/bash
# Exercise the linked modules without using the caller's startup files or tools.
set -euo pipefail
unset CDPATH

root=$(cd "$(dirname "$0")/.." && pwd -P)
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-runtime.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
sandbox=$(cd "$sandbox" && pwd -P)
home="$sandbox/test home"
config="$home/.config/zsh"
modules="$config/modules"
mkdir -p "$modules"
cd "$home"
ln -s "$root/config/zsh/init.zsh" "$config/init.zsh"
for module in "$root"/config/zsh/modules/*.zsh; do
    ln -s "$module" "$modules/"
done

cat > "$sandbox/prelude.zsh" <<'ZSH'
init=$HOME/.config/zsh/init.zsh
typeset -a trace calls
expect() {
    if [[ $2 != "$3" ]]; then
        print -ru2 -- "FAIL $1, expected <$2>, got <$3>"
        exit 1
    fi
}
ZSH

run_zsh() {
    # Deliberately repeat /usr/bin to exercise PATH deduplication.
    env -i HOME="$home" PATH=/usr/bin:/bin:/usr/bin /bin/zsh -df "$@" \
        -c "$(cat "$sandbox/prelude.zsh" -)"
}

# Noninteractive shells should tolerate missing NVM, plugins and overrides.
run_zsh <<'ZSH'
export EDITOR=chosen
source "$init" || exit 1
expect editor chosen "$EDITOR"
expect 'no NVM' 0 "${+functions[nvm]}"
expect 'core function' 1 "${+functions[mkcd]}"
expect 'core alias' 1 "${+aliases[ll]}"
mkcd 'nested dir/subdir' || exit 1
expect 'mkcd' "$HOME/nested dir/subdir" "$PWD"
ZSH

# Simulate the same tool in an inherited directory and the user's bin.
mkdir -p "$home/.local/bin" "$home/inherited" "$home/active node/bin"
for dir in "$home/inherited" "$home/.local/bin" "$home/active node/bin"; do
    touch "$dir/path-probe"
    chmod +x "$dir/path-probe"
done

run_zsh <<'ZSH'
path=("$HOME/inherited" "${path[@]}")
source "$init" || exit 1
expect 'append keeps inherited tool' "$HOME/inherited/path-probe" "$(whence -p path-probe)"
expect 'append keeps existing order' "$HOME/inherited:/usr/bin:/bin:$HOME/.local/bin" "${(j.:.)path[1,4]}"
ZSH

echo 'dotfiles_path prepend' > "$config/local.zsh"
run_zsh <<'ZSH'
path=("$HOME/inherited" "${path[@]}" "$HOME/.local/bin")
export NVM_BIN="$HOME/active node/bin"
source "$init" || exit 1
expect 'prepend prefers local tool' "$HOME/.local/bin/path-probe" "$(whence -p path-probe)"
expected=("$HOME/.local/bin")
for dir in /opt/homebrew/bin /opt/homebrew/sbin; do
    [[ -d $dir ]] && expected+=("$dir")
done
expected+=("$HOME/inherited" /usr/bin /bin)
expect 'prepend order and deduplication' "${(j.:.)expected}" "${(j.:.)path[1,$#expected]}"
first_path=$PATH
source "$init" || exit 1
expect 'stable prepend' "$first_path" "$PATH"
# An active NVM takes precedence. A stale NVM_BIN alone must not add it.
path=("$NVM_BIN" "${path[@]}")
source "$init" || exit 1
expect 'active NVM first' "$NVM_BIN/path-probe" "$(whence -p path-probe)"
expect 'local bin follows NVM' "$HOME/.local/bin" "$path[2]"
ZSH

# Numbered files can be added without changing init.zsh.
echo 'trace+=(second)' > "$modules/03-b.zsh"
echo 'trace+=(first)' > "$modules/03-a.zsh"
echo 'trace+=(last)' > "$modules/89-last.zsh"
echo 'trace+=(ignored)' > "$modules/other.zsh"
echo 'trace+=(local); export EDITOR=local' > "$config/local.zsh"

bin="$home/Applications/Visual Studio Code.app/Contents/Resources/app/bin"
plugins="$home/.local/share/dotfiles/plugins"
mkdir -p "$home/.nvm" "$home/.local/bin" "$bin" \
    "$plugins/zsh-autosuggestions" "$plugins/zsh-syntax-highlighting"
touch "$bin/code"
chmod +x "$bin/code"
echo 'trace+=(nvm); calls+=(nvm); nvm() { :; }' > "$home/.nvm/nvm.sh"
echo 'trace+=(suggest); calls+=(suggest); _zsh_autosuggest_start() { :; }' \
    > "$plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"
echo 'trace+=(highlight); calls+=(highlight); _zsh_highlight() { :; }' \
    > "$plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# Early preferences must reach even module 00, and must apply before NVM.
echo 'trace+=(early); DOTFILES_NVM_MODE=eager' > "$config/local.early.zsh"
cat > "$modules/00-test.zsh" <<'ZSH'
trace+=("00-${DOTFILES_NVM_MODE:-missing}")
ZSH
run_zsh -i <<'ZSH'
# Test app discovery before any system Homebrew bin directory enters PATH.
source "$HOME/.config/zsh/modules/60-vscode.zsh" || exit 1
expect 'Code CLI' "$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" "$(command -v code)"
source "$init" || exit 1
expect order 'early 00-eager first second nvm last local suggest highlight' "${trace[*]}"
expect override local "$EDITOR"
expect 'local bin' "$HOME/.local/bin" "${path[(re)$HOME/.local/bin]}"
expect NVM_DIR "$HOME/.nvm" "$NVM_DIR"
first_path=$PATH
source "$init" || exit 1
expect 'stable PATH' "$first_path" "$PATH"
typeset -aU unique_path
unique_path=("${path[@]}")
expect 'unique PATH' "$#unique_path" "$#path"
expect 'load tools once' 'nvm suggest highlight' "${calls[*]}"
ZSH

rm "$config/local.early.zsh" "$modules/00-test.zsh"
run_zsh -i <<'ZSH'
alias ll='ls -l'
mkcd() { :; }
existing_mkcd=$functions[mkcd]
nvm() { :; }
_zsh_autosuggest_start() { :; }
_zsh_highlight() { :; }
source "$init" || exit 1
expect 'preloaded tools' '' "${calls[*]}"
expect 'existing alias' 'ls -l' "$aliases[ll]"
expect 'existing function' "$existing_mkcd" "$functions[mkcd]"
ZSH

# Relative paths in inherited variables must never load scripts from a checkout.
mkdir -p relative/plugins/zsh-autosuggestions
echo 'exit 55' > relative/nvm.sh
echo 'exit 55' > relative/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
run_zsh -i <<'ZSH'
NVM_DIR=relative ZSH_CUSTOM=relative
source "$init" || exit 1
expect 'relative tool paths ignored' 'suggest highlight' "${calls[*]}"
ZSH

# All optional shell preferences are dormant until requested in local.zsh.
mkdir -p "$home/Library/pnpm/bin" project/subdir other/subdir
printf '%s\n' 'v22' > project/.nvmrc
printf '%s\n' 'missing' > other/.nvmrc
run_zsh -i <<'ZSH'
source "$init" || exit 1
expect 'pnpm off' 0 "${+PNPM_HOME}"
expect 'automatic switching off' 0 "${+_dotfiles_project}"
expect 'history sharing off' off "$options[sharehistory]"
ZSH

cat >> "$config/local.zsh" <<'ZSH'
dotfiles_history
dotfiles_completion
dotfiles_pnpm
dotfiles_auto_nvm
ZSH
run_zsh -i <<'ZSH'
HISTFILE="$HOME/private-history"
HISTSIZE=80000
nvm() {
    calls+=("$*")
    [[ $PWD != "$HOME/other"* || -e "$HOME/available" ]]
}
source "$init" || exit 1
expect 'history path' "$HOME/private-history" "$HISTFILE"
expect 'history size' 80000 "$HISTSIZE"
expect 'history sharing' on "$options[sharehistory]"
expect 'completion initialized' 1 "${+functions[compdef]}"
expect 'pnpm home' "$HOME/Library/pnpm" "$PNPM_HOME"
expect 'pnpm bin' "$PNPM_HOME/bin" "${path[(re)$PNPM_HOME/bin]}"
compinit() { exit 55; }
source "$init" || exit 1
calls=()
cd project
cd subdir
expect 'one switch per project' 'use --silent' "${calls[*]}"
cd "$HOME"
expect 'return to default' 'use --silent use --silent default' "${calls[*]}"
calls=()
cd other 2> "$HOME/missing-version"
expect 'missing version warning' yes "$([[ -s $HOME/missing-version ]] && echo yes)"
cd subdir 2> "$HOME/duplicate-warning"
cd .. 2>> "$HOME/duplicate-warning"
expect 'one attempt per failed project visit' 'use --silent' "${calls[*]}"
[[ ! -s $HOME/duplicate-warning ]] || exit 1
cd "$HOME"
expect 'failed switch leaves current version alone' 'use --silent' "${calls[*]}"
touch available
cd other
expect 'retry when re-entering' 'use --silent use --silent' "${calls[*]}"
cd "$HOME"
expect 'success restores default on exit' 'use --silent default' "$calls[-1]"
ZSH

printf '%s\n' 'Runtime tests passed.'
