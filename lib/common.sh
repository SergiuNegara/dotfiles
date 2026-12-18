# shellcheck shell=bash
log()  { printf '%s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; return 1; }

trap_signals() {
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
}

missing() {
    if [[ $MODE == check ]]; then
        fail "Pending change: $*"
    else
        log "Would $*"
    fi
}

# Validate even in previews. Each parent walk stops at HOME and only strips
# a component from an absolute child path, so it cannot stall on "" or "foo".
validate_dir() {
    local dir=$1
    if [[ $dir != "$HOME" && $dir != "$HOME/"* ]] ||
       [[ $dir/ == *'/../'* || $dir/ == *'/./'* || $dir == *'//'* ]]; then
        fail "Unsafe directory: $dir"
        return 1
    fi
    while [[ $dir == "$HOME/"* ]]; do
        if [[ -L $dir || ( -e $dir && ! -d $dir ) ]]; then
            fail "Expected an ordinary directory at $dir"
            return 1
        fi
        dir=${dir%/*}
    done
}

check_writable() {
    local dir=$1
    validate_dir "$dir" || return 1
    while [[ $dir == "$HOME/"* && ! -d $dir ]]; do dir=${dir%/*}; done
    if [[ ! -d $dir || ! -w $dir || ! -x $dir ]]; then
        fail "Cannot write to $dir"
        return 1
    fi
}

ensure_dir() {
    if [[ -d $1 ]]; then
        validate_dir "$1"
    else
        check_writable "$1" || return 1
        if [[ $MODE == apply ]]; then mkdir -p "$1" || return 1; fi
    fi
}
