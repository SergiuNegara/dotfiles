#!/bin/bash
# Exercise the real Git client with a tiny local origin and no network access.
set -euo pipefail
unset CDPATH
repo=$(cd "$(dirname "$0")/.." && pwd -P)
temp_root=${TMPDIR:-/tmp}
sandbox=$(mktemp -d "${temp_root%/}/dotfiles-git.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
mkdir "$sandbox/home" "$sandbox/origin"

env -i HOME="$sandbox/home" TMPDIR="$sandbox" PATH=/usr/bin:/bin GIT_ALLOW_PROTOCOL=file \
    /bin/bash -euo pipefail -s -- "$repo" "$sandbox/origin" <<'TEST'
trap 'echo "Download test failed on line $LINENO" >&2' ERR
source "$1/lib/common.sh"
source "$1/lib/download.sh"
origin=$2
target="$HOME/path with spaces/tool"
# Use a file URL so Git runs upload-pack and honors the partial clone filter.
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.file://$origin.insteadOf"
export GIT_CONFIG_VALUE_0=https://github.com/example/fixture.git

git init -q -b main "$origin"
git -C "$origin" config uploadpack.allowFilter true
for label in baseline pin latest; do
    printf '%s\n' "$label" > "$origin/entry"
    git -C "$origin" add entry
    git -C "$origin" -c user.name=Fixture -c user.email=fixture@example.invalid \
        commit -qm "$label"
done
pin=$(git -C "$origin" rev-parse HEAD~1)
install_fixture() { install_project example/fixture "$1" "$target" "$2"; }
reject() {
    if "$@" > /dev/null 2>&1; then
        echo "Unexpected success for $*" >&2
        exit 1
    fi
}

MODE=plan
install_fixture "$pin" entry > /dev/null
MODE=check
reject install_fixture "$pin" entry
[[ -z $(ls -A "$HOME") ]]
MODE=apply
reject install_project example/fixture "$pin" "$HOME/../outside/tool" entry
reject install_project example/fixture "$pin" relative entry
reject install_fixture "$pin" absent
reject install_fixture 0000000000000000000000000000000000000000 entry
[[ ! -e $target && -z $(ls -A "${target%/*}") ]]
mkdir "$target"
reject install_fixture "$pin" entry
rmdir "$target"
install_fixture "$pin" entry > /dev/null
[[ $(cat "$target/entry") == pin && $(git -C "$target" rev-parse HEAD) == "$pin" ]]
[[ -z $(find "$HOME" -name '.dotfiles-download.*') ]]
[[ $(git -C "$target" rev-parse --is-shallow-repository) == false ]]
[[ $(git -C "$target" config --get remote.origin.partialclonefilter) == blob:none ]]
# Each history lookup triggers its own fetch. Keep the setting command-local.
[[ -z $(git -C "$target" config --local --get promisor.quiet) ]]
[[ $(git -C "$target" -c promisor.quiet=true show HEAD^:entry) == baseline ]]
[[ $(git -C "$target" -c promisor.quiet=true show origin/main:entry) == latest ]]
[[ $(cat "$target/entry") == pin ]]
printf 'locally maintained\n' > "$target/entry"
install_fixture "$pin" entry > /dev/null
[[ $(cat "$target/entry") == 'locally maintained' ]]
TEST
echo 'Passed offline Git installation, pinned checkout, history access, cleanup and reuse.'
