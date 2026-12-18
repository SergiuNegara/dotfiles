#!/bin/bash
set -euo pipefail
unset CDPATH
root=$(cd "$(dirname "$0")/.." && pwd -P)
temp_root=${TMPDIR:-/tmp}
sandbox=$(mktemp -d "${temp_root%/}/dotfiles-nvm.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
home="$sandbox/isolated home"
nvm="$home/custom NVM"
mkdir -p "$nvm/bin"
module="$root/config/zsh/modules/50-nvm.zsh"
run_zsh() {
    env -i PATH=/usr/bin:/bin HOME="$home" NVM_DIR="$nvm" MODULE="$module" \
        /bin/zsh -dfe "$@"
}

cat > "$nvm/nvm.sh" <<'ZSH'
(( $# == 0 )) || return 77
print loaded >> "$HOME/count"
path=("$NVM_DIR/bin" "${path[@]}")
nvm() { print -r -- "nvm $*"; }
ZSH
for tool in node npm npx corepack pnpm yarn; do
    cat > "$nvm/bin/$tool" <<'TOOL'
#!/bin/sh
[ "$#" = 3 ] && [ "$1" = 'two words' ] && [ "$2" = '--no-use' ] && [ "$3" = '*' ] || exit 99
echo "${0##*/}"
exit 42
TOOL
    chmod +x "$nvm/bin/$tool"
    run_zsh -s -- "$tool" <<'ZSH'
source "$MODULE"
source "$MODULE"
[[ ! -f $HOME/count ]] || exit 1
# The first invocation must change this shell's PATH and preserve status.
result=0
"$1" 'two words' --no-use '*' > "$HOME/output" || result=$?
[[ $result == 42 && $(<"$HOME/output") == "$1" ]] || exit 1
[[ $(nvm current) == 'nvm current' && $(whence -p node) == "$NVM_DIR/bin/node" ]] || exit 1
[[ $(<"$HOME/count") == loaded && ${+functions[_dotfiles_load_nvm]} == 0 ]] || exit 1
ZSH
    rm "$home/count"
done

run_zsh <<'ZSH'
alias yarn='echo existing'
node() { print existing; }
source "$MODULE"
pnpm() { print later; }
nvm current > "$HOME/output"
[[ $(<"$HOME/output") == 'nvm current' && $(node) == existing ]] || exit 1
[[ $(pnpm) == later && $aliases[yarn] == 'echo existing' ]] || exit 1
ZSH
rm "$home/count"
run_zsh <<'ZSH'
DOTFILES_NVM_MODE=eager
source "$MODULE"
[[ $(<"$HOME/count") == loaded && ${+functions[node]} == 0 ]] || exit 1
ZSH
mkdir "$home/relative"
echo 'exit 55' > "$home/relative/nvm.sh"
run_zsh <<'ZSH'
source "$MODULE"
cd "$HOME"
NVM_DIR=relative
if nvm current; then exit 1; fi
ZSH
echo 'return 16' > "$nvm/nvm.sh"
run_zsh <<'ZSH'
source "$MODULE"
if nvm current; then exit 1; fi
(( ! $+functions[nvm] && ! $+functions[node] )) || exit 1
ZSH
echo "Passed lazy and eager NVM, first calls, arguments, status and existing commands."
