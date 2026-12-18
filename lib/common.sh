# shellcheck shell=bash
log()  { printf '%s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
fail() { printf 'Error: %s\n' "$*" >&2; return 1; }

missing() {
    if [[ $MODE == check ]]; then
        fail "Pending change: $*"
    else
        log "Would $*"
    fi
}

# Check every component even during a preview. Never create a file through
# a symlinked parent or an environment variable pointing outside the home.
ensure_dir() {
    local dir=$1 parent=$1
    if [[ $dir != "$HOME" && $dir != "$HOME/"* ]] ||
       [[ $dir/ == *'/../'* || $dir/ == *'/./'* || $dir == *'//'* ]]; then
        fail "Unsafe directory: $dir"
        return 1
    fi
    while [[ $parent != "$HOME" ]]; do
        if [[ -L $parent || ( -e $parent && ! -d $parent ) ]]; then
            fail "Expected an ordinary directory at $parent"
            return 1
        fi
        parent=${parent%/*}
    done
    if [[ $MODE == apply && ! -d $dir ]]; then
        mkdir -p "$dir" || return 1
    fi
}
