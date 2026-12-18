#!/bin/bash
set -euo pipefail
unset CDPATH
root=$(cd "$(dirname "$0")/.." && pwd -P)
temp_root=${TMPDIR:-/tmp}
sandbox=$(mktemp -d "${temp_root%/}/dotfiles-nvm.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
home="$sandbox/isolated home"
nvm="$home/custom NVM"
mkdir -p "$nvm/alias/lts" "$home/standalone" "$home/hook repo"
cd "$home"
run_zsh() {
    env -i PATH=/usr/bin:/bin HOME="$home" NVM_DIR="$nvm" TMPDIR="$sandbox" \
        MODULES="$root/config/zsh/modules" GIT_ALLOW_PROTOCOL=file /bin/zsh -dfe "$@"
}

# The stub records loading, distinguishing delegation from the lazy first call.
cat > "$nvm/nvm.sh" <<'ZSH'
print -r -- "${1:-eager}" >> "$HOME/count"
nvm() { print -rl -- "$@"; return 42; }
ZSH
for version in 22.1.3 22.9.0 22.11.1 22.11.10 23.0.0; do
    bin="$nvm/versions/node/v$version/bin"
    mkdir -p "$bin"
    printf '#!/bin/sh\necho "v%s"\n' "$version" > "$bin/node"
    printf '#!/usr/bin/env node\n' > "$bin/global-cli"
    chmod +x "$bin/node" "$bin/global-cli"
done

check_default() {
    echo "$1" > "$nvm/alias/default"
    run_zsh -s -- "$2" <<'ZSH'
source "$MODULES/50-nvm.zsh"
source "$MODULES/50-nvm.zsh"
[[ $(/bin/sh -c 'node --version') == "$1" && $(global-cli) == "$1" ]] || exit 1
[[ $NVM_BIN == "$NVM_DIR/versions/node/$1/bin" && ! -f $HOME/count ]] || exit 1
ZSH
}
check_default v22.11.1 v22.11.1
check_default 22.1 v22.1.3
check_default 22 v22.11.10
check_default node v23.0.0
echo 'lts/example' > "$nvm/alias/lts/*"
echo 'v22.11.1' > "$nvm/alias/lts/example"
echo 'lts/*' > "$nvm/alias/team"
check_default team v22.11.1
check_default 'lts/*' v22.11.1

# Git launches the hook under sh, before any direct call to Node or NVM.
cat > "$home/hook repo/pre-commit" <<'SH'
#!/bin/sh
global-cli > "$HOME/hook-result"
SH
chmod +x "$home/hook repo/pre-commit"
for tool in pnpm yarn corepack; do
    printf '#!/bin/sh\necho standalone\n' > "$home/standalone/$tool"
    chmod +x "$home/standalone/$tool"
done
run_zsh <<'ZSH'
source "$MODULES/50-nvm.zsh"
git init -q "$HOME/hook repo"
git -C "$HOME/hook repo" -c core.hooksPath="$HOME/hook repo" \
    -c user.name=Fixture -c user.email=fixture@example.invalid commit --allow-empty -qm probe
[[ $(<"$HOME/hook-result") == v22.11.1 ]] || exit 1
source "$MODULES/70-preferences.zsh"
PNPM_HOME="$HOME/standalone"
dotfiles_pnpm
for tool in node npm npx pnpm yarn corepack; do
    (( ! $+functions[$tool] )) || exit 1
done
for tool in pnpm yarn corepack; do
    [[ $("$tool") == standalone ]] || exit 1
done
[[ ! -e $HOME/count ]] || exit 1
result=0
nvm 'two words' '--version' '*' > "$HOME/args" || result=$?
[[ $result == 42 && $(<"$HOME/args") == $'two words\n--version\n*' ]] || exit 1
nvm current >/dev/null || [[ $? == 42 ]]
[[ $(<"$HOME/count") == --no-use ]] || exit 1
ZSH
rm "$home/count"
echo 'Passed default versions, child shells, Git hooks, standalone tools and first NVM call.'

run_zsh <<'ZSH'
path=("$NVM_DIR/versions/node/v22.9.0/bin" "${path[@]}")
alias yarn='echo existing'
node() { print existing; }
source "$MODULES/50-nvm.zsh"
[[ $(node) == existing && $aliases[yarn] == 'echo existing' ]] || exit 1
[[ $(/bin/sh -c node) == v22.9.0 && ! -f $HOME/count ]] || exit 1
ZSH
run_zsh <<'ZSH'
DOTFILES_NVM_MODE=eager
source "$MODULES/50-nvm.zsh"
[[ $(<"$HOME/count") == eager ]] || exit 1
ZSH
rm "$home/count"
echo cycle > "$nvm/alias/cycle"
for spec in 20 cycle 'lts/missing' '../unexpected'; do
    echo "$spec" > "$nvm/alias/default"
    run_zsh <<'ZSH'
source "$MODULES/50-nvm.zsh"
[[ $(<"$HOME/count") == eager && -z $(whence -p node) ]] || exit 1
ZSH
    rm "$home/count"
done

echo system > "$nvm/alias/default"
mkdir "$home/relative"
echo 'exit 55' > "$home/relative/nvm.sh"
run_zsh <<'ZSH'
source "$MODULES/50-nvm.zsh"
[[ ! -e $HOME/count && -z $(whence -p node) ]] || exit 1
NVM_DIR=relative
if nvm current; then exit 1; fi
ZSH
echo 'return 16' > "$nvm/nvm.sh"
run_zsh <<'ZSH'
source "$MODULES/50-nvm.zsh"
if nvm current; then exit 1; fi
(( ! $+functions[nvm] && ! $+functions[node] )) || exit 1
ZSH
echo 'Passed active versions, eager mode, unresolved aliases, system and loader failures.'
