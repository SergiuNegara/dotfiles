#!/bin/bash
# shellcheck disable=SC2016 # Quoted code is expanded by the isolated child shells.
# Offline integration tests. Everything writable lives inside a disposable home.
set -euo pipefail
unset CDPATH
root=$(cd "$(dirname "$0")/.." && pwd -P)
temp_root=${TMPDIR:-/tmp}
sandbox=$(mktemp -d "${temp_root%/}/dotfiles-bootstrap.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
trap 'exit 1' HUP INT TERM
repo="$sandbox/test checkout"
mkdir "$repo"
cp -R "$root"/{bootstrap.sh,lib,steps,config} "$repo/"
cd "$sandbox"

die() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
trap 'die "unexpected failure on line $LINENO"' ERR
home="$sandbox/empty home"
mkdir "$home"

# No system or user Git configuration is needed for the local fixtures.
isolated() {
    env -i HOME="$home" TMPDIR="$sandbox" PATH=/usr/bin:/bin GIT_ALLOW_PROTOCOL=file "$@"
}
run() {
    isolated "$repo/bootstrap.sh" "$@" > "$sandbox/log"
}
reject() {
    if run "$@" 2> "$sandbox/error"; then die "accepted $*"; fi
}

# Bound CPU time so a regression in either parent walk cannot hang the suite.
for bad in "$sandbox/missing/child" relative "" "$home/../escape" /; do
    status=0
    isolated /bin/bash -c 'ulimit -t 2; source "$1/lib/common.sh"; check_writable "$2"' \
        bash "$repo" "$bad" 2> error || status=$?
    [[ $status == 1 ]] || die "unexpected check_writable status $status"
done
for signal in INT TERM HUP; do
    status=0
    isolated /bin/bash -c 'source "$1/lib/common.sh"; trap_signals; kill -s "$2" "$$"' \
        bash "$repo" "$signal" || status=$?
    case "$signal-$status" in INT-130|TERM-143|HUP-129) ;; *) die "$signal returned $status" ;; esac
done
run --dry-run --vscode 2> error
grep -q 'run --config' error
run --dry-run --config --vscode 2> error
[[ ! -s error ]]
echo "Passed directory guards, signal handling and loader warnings."

# Neither preview nor check may create state. An invalid option must stop
# parsing before the first selected step runs.
run
grep -q 'Preview only' log
run --dry-run --all
grep -q 'download nvm-sh/nvm' log
reject --check
reject --config --invalid
reject --dry-run --check --config
reject --interactive --config
printf '\n\n\n\n\n\n\n' | run --interactive
[[ -z $(ls -A "$home") ]]
printf 'y\n\n\n\n\n\n\n' | run --interactive
config="$home/.config/zsh"
[[ -L $config/init.zsh && ! -e $home/.zshrc && ! -e $home/.local/state/dotfiles/backups ]]
[[ ! -e $config/modules/60-vscode.zsh && ! -e $config/modules/90-autosuggestions.zsh ]]
echo 'export DOTFILES_TEST_LOADED=yes' > "$repo/config/zsh/modules/42-added.zsh"
echo 'export DOTFILES_TEST_LOCAL=yes' > "$repo/config/zsh/modules/43-ignored.local.zsh"
run --config --config
[[ -L $config/modules/42-added.zsh && ! -e $config/modules/43-ignored.local.zsh ]]
run --zshrc --vscode
run --check --zshrc --config --vscode
isolated /bin/zsh -dfc 'source "$HOME/.zshrc" && [[ $DOTFILES_TEST_LOADED == yes ]] && whence mkcd' > /dev/null
[[ ! -e $home/.local/state/dotfiles/backups ]]
echo "Passed previews, interactive choices and a fresh install."

selection="$home/.local/state/dotfiles/selection"
printf '%s\n' config vscode zshrc | cmp - "$selection"
cp "$selection" expected
unlink "$config/modules/60-vscode.zsh"
reject --check
run --check --config
run
grep -q -- '--vscode' log
[[ ! -L $config/modules/60-vscode.zsh ]]
run --saved
run --check
reject --saved --all
reject --saved --interactive
mkdir "$home/.nvm"
reject --nvm
cmp expected "$selection"
printf '%s\n' 'touch unexpected' > "$selection"
reject --saved
reject --check
[[ ! -e unexpected ]]
unlink "$selection"
ln -s "$sandbox/expected" "$selection"
reject --saved
run --config 2> error
grep -q 'could not save' error
cmp "$selection" expected
echo "Passed saved selections, incremental installs and safe replay."

# Existing files include an unterminated template, a dangling symlink and a
# link to a directory. None of the contents behind the links may be changed.
home="$sandbox/existing home"
config="$home/.config/zsh"
modules="$config/modules"
backup_root="$home/.local/state/dotfiles/backups"
mkdir -p "$modules" "$home/.oh-my-zsh" "$home/.nvm" "$sandbox/untouched"
printf '%s\n' 'typeset -g loaded_omz=yes' > "$home/.oh-my-zsh/oh-my-zsh.sh"
printf '%s\n' 'nvm() { :; }' > "$home/.nvm/nvm.sh"
printf '%s\n' '# Original template' 'plugins=(git)' > template
printf '%s' 'source "$HOME/.oh-my-zsh/oh-my-zsh.sh"' >> template
cp template "$home/.zshrc"
printf 'original\n' > "$config/init.zsh"
printf 'export EDITOR=local\n' > "$config/local.zsh"
echo 'export EDITOR=early' > "$config/local.early.zsh"
touch "$config/unrelated"
ln -s ../missing "$modules/20-path.zsh"
ln -s "$sandbox/untouched" "$modules/30-aliases.zsh"
for name in zsh-autosuggestions zsh-syntax-highlighting; do
    plugin="$home/.oh-my-zsh/custom/plugins/$name"
    mkdir -p "$plugin"
    touch "$plugin/$name.zsh"
done

# A bad backup location must block every selected step, even in a preview.
ln -s "$sandbox/untouched" "$home/.local"
reject --dry-run --config --zshrc
reject --config --zshrc
[[ ! -e $modules/10-environment.zsh && ! -L $config/init.zsh ]]
unlink "$home/.local"

run --dry-run --all
cmp template "$home/.zshrc"
[[ ! -e $backup_root ]]
run --all
[[ -L $modules/60-vscode.zsh && -L $modules/90-autosuggestions.zsh && -L $modules/99-syntax-highlighting.zsh ]]
[[ -z $(ls -A "$sandbox/untouched") && -f $config/unrelated ]]
[[ $(cat "$config/local.zsh") == 'export EDITOR=local' ]]
[[ $(grep -c '^# >>> dotfiles >>>$' "$home/.zshrc") == 1 ]]
head -c "$(wc -c < template | tr -d ' ')" "$home/.zshrc" | cmp template -
isolated /bin/zsh -dfc 'source "$HOME/.zshrc" && [[ $loaded_omz == yes && $EDITOR == local ]] && whence nvm' > /dev/null
cp "$home/.zshrc" installed
run --all
run --check --all
run --check
grep -q -- '--syntax-highlighting' log
cmp installed "$home/.zshrc"
[[ $(cat "$config/local.early.zsh") == 'export EDITOR=early' ]]
set -- "$backup_root"/*
[[ $# == 1 && -f $1/manifest ]]
backup=$1
[[ $(wc -l < "$backup/manifest") -eq 4 ]]
cmp template "$backup/.zshrc"
[[ $(cat "$backup/.config/zsh/init.zsh") == original ]]
[[ $(readlink "$backup/.config/zsh/modules/20-path.zsh") == ../missing ]]
[[ $(readlink "$backup/.config/zsh/modules/30-aliases.zsh") == "$sandbox/untouched" ]]

# Exercise the manual rollback procedure for every backed-up path.
while IFS= read -r name; do
    mv "$home/$name" "$home/$name.after"
    cp -pPR "$backup/$name" "$home/$name"
done < "$backup/manifest"
cmp template "$home/.zshrc"
[[ $(cat "$config/init.zsh") == original && $(readlink "$modules/20-path.zsh") == ../missing ]]
echo "Passed preservation, reuse, idempotence and backup restoration."

home="$sandbox/conflicts"
mkdir "$home"
ln -s "$sandbox/untouched" "$home/.config"
reject --config
unlink "$home/.config"
mkdir -p "$home/.config/zsh/init.zsh"
reject --config
[[ ! -e $home/.config/zsh/modules ]]
ln -s "$sandbox/template" "$home/.zshrc"
reject --zshrc
[[ -L $home/.zshrc ]]
unlink "$home/.zshrc"
if isolated env ZDOTDIR="$home/other" "$repo/bootstrap.sh" --zshrc > log 2>&1; then
    die "custom ZDOTDIR was ignored"
fi
[[ ! -e $home/.zshrc ]]
for line in '# >>> dotfiles >>>' 'source "$HOME/.config/zsh/init.zsh"' 'if [['; do
    printf '%s\n' "$line" > "$home/.zshrc"
    reject --zshrc
    [[ $(cat "$home/.zshrc") == "$line" ]]
done
[[ -z $(ls -A "$sandbox/untouched") && ! -e $home/.local ]]
echo "Passed conflict handling."
