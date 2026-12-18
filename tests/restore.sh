#!/bin/bash
# Offline round trip through a real bootstrap snapshot. Never use the login home.
set -euo pipefail
unset CDPATH
root=$(cd "$(dirname "$0")/.." && pwd -P)
temp_root=${TMPDIR:-/tmp}
sandbox=$(mktemp -d "${temp_root%/}/dotfiles-restore.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
trap 'exit 1' HUP INT TERM
cd "$sandbox"
sandbox=$(pwd -P)
repo="$sandbox/test checkout"
home="$sandbox/test home"
config="$home/.config/zsh"
backups="$home/.local/state/dotfiles/backups"
mkdir -p "$repo" "$config/modules" untouched
cp -R "$root"/{bootstrap.sh,lib,steps,config} "$repo/"

die() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
trap 'die "unexpected failure on line $LINENO"' ERR
run() {
    env -i HOME="$home" TMPDIR="$sandbox" PATH=/usr/bin:/bin GIT_ALLOW_PROTOCOL=file \
        "$repo/bootstrap.sh" "$@" </dev/null >log
}
reject() {
    if run "$@" 2>error; then die "accepted $*"; fi
}

printf '# original template' > template
cp template "$home/.zshrc"
echo original > "$config/init.zsh"
echo private > "$config/local.zsh"
ln -s ../missing "$config/modules/20-path.zsh"
ln -s "$sandbox/untouched" "$config/modules/30-aliases.zsh"
run --config --zshrc
cp "$home/.zshrc" installed
set -- "$backups"/*
[[ $# == 1 && -f $1/manifest ]]
snapshot=$1
name=${snapshot##*/}
cp "$snapshot/manifest" manifest

run --dry-run --restore "$name"
reject --restore
reject --restore "$snapshot"
reject --restore "../backups/$name"
reject --restore "$name" --config
reject --check --restore "$name"

# Corrupt a separate copy. Each bad entry follows a valid entry, so late
# validation could otherwise overwrite .zshrc before discovering the problem.
bad=20260101_123456.abcdefgh
copy="$backups/$bad"
cp -pPR "$snapshot" "$copy"
run --dry-run --restore "$bad"
echo replacement > "$copy/.config/zsh/local.zsh"
: > "$copy/manifest"
reject --restore "$bad"
for entry in '' .zshrc .config/zsh/local.zsh .config/zsh/../../.zshrc; do
    printf '%s\n' .zshrc "$entry" > "$copy/manifest"
    reject --restore "$bad"
done
unlink "$copy/manifest"
ln -s "$sandbox/manifest" "$copy/manifest"
reject --restore "$bad"
unlink "$copy/manifest"
cp manifest "$copy/manifest"
mv "$copy/.config" saved
ln -s "$sandbox/saved" "$copy/.config"
reject --restore "$bad"
mv "$copy" invalid

# Even a valid manifest cannot write through a symlinked destination parent.
mv "$home/.config" actual
ln -s "$sandbox/actual" "$home/.config"
reject --restore "$name"
unlink "$home/.config"
mv actual "$home/.config"
cmp installed "$home/.zshrc"
mv "$home/.zshrc" current
mkdir "$home/.zshrc"
reject --restore "$name"
rmdir "$home/.zshrc"
mv current "$home/.zshrc"
set -- "$backups"/*
[[ $# == 1 && -L $config/init.zsh && $(cat "$config/local.zsh") == private ]]

run --restore "$name"
run --restore "$name"
set -- "$backups"/*
[[ $# == 2 ]]
displaced=$1
if [[ $1 == "$snapshot" ]]; then displaced=$2; fi
cmp installed "$displaced/.zshrc"
cmp manifest "$snapshot/manifest"
for base in "$snapshot" "$home"; do
    cmp template "$base/.zshrc"
    [[ $(cat "$base/.config/zsh/init.zsh") == original ]]
    [[ $(readlink "$base/.config/zsh/modules/20-path.zsh") == ../missing ]]
    [[ $(readlink "$base/.config/zsh/modules/30-aliases.zsh") == "$sandbox/untouched" ]]
done
[[ $(cat "$config/local.zsh") == private && -z $(ls -A untouched) ]]

# Verify displaced links were saved as links and can be restored again.
[[ -L $displaced/.config/zsh/init.zsh && -L $displaced/.config/zsh/modules/20-path.zsh ]]
run --restore "${displaced##*/}"
run --check --config --zshrc
cmp installed "$home/.zshrc"
[[ $(cat "$config/local.zsh") == private && -z $(ls -A untouched) ]]
echo "Passed restore safety, idempotence and round-trip recovery."

stale=45-retired.zsh
modules="$config/modules"
ln -s "$repo/config/zsh/modules/$stale" "$modules/$stale"
ln -s "$sandbox/outside/missing" "$modules/46-external.zsh"
ln -s "$repo/config/zsh/modules/47-test.local.zsh" "$modules/47-test.local.zsh"
old="$sandbox/old checkout/config/zsh/modules/48-removed.zsh"
ln -s "$old" "$modules/48-removed.zsh"
run --dry-run --prune
grep -q "$stale" log
[[ -L $modules/$stale ]]
reject --prune --config
run --prune
[[ ! -L $modules/$stale && -L $modules/46-external.zsh && -L $modules/47-test.local.zsh ]]
run --prune
set -- "$backups"/*
[[ $# == 3 && -f $modules/20-path.zsh ]]
[[ $(readlink "$modules/48-removed.zsh") == "$old" ]]
for snapshot in "$@"; do
    if [[ -L $snapshot/.config/zsh/modules/$stale ]]; then
        run --restore "${snapshot##*/}"
    fi
done
[[ -L $modules/$stale ]]
echo "Passed conservative cleanup and restoration of broken links."
