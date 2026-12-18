# shellcheck shell=bash
log()  { printf '%s\n' "$*"; }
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
    if [[ ! -d $dir ]]; then
        check_writable "$dir" || return 1
        if [[ $MODE == apply ]]; then mkdir -p "$dir" || return 1; fi
    fi
}

check_writable() {
    local dir=$1
    while [[ ! -d $dir && $dir != "$HOME" ]]; do dir=${dir%/*}; done
    if [[ ! -w $dir || ! -x $dir ]]; then
        fail "Cannot write to $dir"
        return 1
    fi
}
