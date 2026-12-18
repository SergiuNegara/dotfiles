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

run_zsh -i <<'ZSH'
# Test app discovery before any system Homebrew bin directory enters PATH.
source "$HOME/.config/zsh/modules/60-vscode.zsh" || exit 1
expect 'Code CLI' "$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" "$(command -v code)"
source "$init" || exit 1
expect order 'first second nvm last local suggest highlight' "${trace[*]}"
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

printf '%s\n' 'Runtime tests passed.'
