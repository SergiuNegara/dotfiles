#!/bin/bash
# Exercise the real Git client with a tiny local origin and no network access.
set -euo pipefail
unset CDPATH
repo=$(cd "$(dirname "$0")/.." && pwd -P)
temp_root=${TMPDIR:-/tmp}
sandbox=$(mktemp -d "${temp_root%/}/dotfiles-git.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
mkdir "$sandbox/home" "$sandbox/origin"

cat > "$sandbox/fixture.sh" <<'TEST'
[[ -t 2 ]] || { echo "Expected a terminal on stderr"; exit 1; }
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

# Emulate Git before 2.46 while still using real Git for every operation.
# On the first run, take the origin offline between clone and checkout.
git() {
    command git "${@/promisor.quiet=true/promisor.quiet=false}" || return 1
    if [[ $1 == clone && $offline == yes ]]; then mv "$origin" "$origin.offline"; fi
}
offline=yes
if install_fixture "$pin" entry > /dev/null 2>"$TMPDIR/failure.log"; then
    echo "Checkout unexpectedly succeeded without its origin" >&2
    exit 1
fi
grep -q 'fatal:' "$TMPDIR/failure.log"
[[ ! -e $target && -z $(ls -A "${target%/*}") ]]
mv "$origin.offline" "$origin"
offline=no
install_fixture "$pin" entry > /dev/null
[[ $(cat "$target/entry") == pin && $(git -C "$target" rev-parse HEAD) == "$pin" ]]
[[ -z $(find "$HOME" -name '.dotfiles-download.*') ]]
[[ $(git -C "$target" rev-parse --is-shallow-repository) == false ]]
[[ $(git -C "$target" config --get remote.origin.partialclonefilter) == blob:none ]]
# Each history lookup triggers its own fetch. Keep the setting command-local.
[[ -z $(git -C "$target" config --local --get promisor.quiet) ]]
read_entry() {
    git -C "$target" -c promisor.quiet=true show "$1:entry" 2>"$TMPDIR/show.log" || {
        cat "$TMPDIR/show.log" >&2
        return 1
    }
}
[[ $(read_entry HEAD^) == baseline ]]
[[ $(read_entry origin/main) == latest ]]
[[ $(cat "$target/entry") == pin ]]
printf 'locally maintained\n' > "$target/entry"
install_fixture "$pin" entry > /dev/null
[[ $(cat "$target/entry") == 'locally maintained' ]]
echo "Fixture complete"
TEST

# Use a pseudo-terminal even when the test runner captures stderr. macOS
# script takes argv directly. The standalone test also runs on util-linux.
fixture=(/bin/bash -euo pipefail "$sandbox/fixture.sh" "$repo" "$sandbox/origin")
if [[ $OSTYPE == linux* ]]; then
    printf -v child '%q ' "${fixture[@]}"
    script_args=(-e -c "$child" /dev/null)
else
    script_args=(/dev/null "${fixture[@]}")
fi
log="$sandbox/terminal.log"
if ! env -i HOME="$sandbox/home" TMPDIR="$sandbox" PATH=/usr/bin:/bin LC_ALL=C \
    GIT_ALLOW_PROTOCOL=file /usr/bin/script -q "${script_args[@]}" </dev/null >"$log" 2>&1 ||
    ! grep -q 'Fixture complete' "$log" ||
    grep -Eq 'remote:|Receiving objects:|Enumerating objects:|Counting objects:' "$log"; then
    cat "$log" >&2
    exit 1
fi
echo 'Passed quiet Git checkout and history access, failure diagnostics, cleanup and reuse.'
