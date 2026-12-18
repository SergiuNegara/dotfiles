# shellcheck shell=bash
# Only the bootstrap's own destinations are eligible. Neither the run name
# nor the contents of a manifest are interpreted as commands or patterns.
restore_entry() {
    local from="$1/$2" to="$HOME/$2" parent
    parent=${to%/*}
    case "$2" in
        .zshrc)
            if [[ -L $from || -L $to || ${ZDOTDIR:-$HOME} != "$HOME" ]]; then
                fail "Cannot restore a symlinked or managed .zshrc"
                return 1
            fi ;;
        .config/zsh/init.zsh) ;;
        .config/zsh/modules/[0-9][0-9]-*.zsh)
            if [[ $parent != "$HOME/.config/zsh/modules" || $2 == *.local.zsh ]]; then
                fail "Invalid module path in backup"
                return 1
            fi ;;
        *) fail "Unexpected path in backup manifest"; return 1 ;;
    esac
    validate_dir "${from%/*}" && validate_dir "$parent" || return 1
    if [[ ! -L $from && ( ! -f $from || ! -r $from || ! -O $from ) ]]; then
        fail "Missing or unsafe backup file: $from"
        return 1
    fi
    if [[ -e $to && ! -L $to && ( ! -f $to || ! -O $to || ! -w $to ) ]]; then
        fail "Leaving conflicting path untouched: $to"
        return 1
    fi
    if [[ -L $from && -L $to ]]; then
        if [[ $(readlink "$from") == "$(readlink "$to")" ]]; then return 0; fi
    elif [[ ! -L $from && ! -L $to && -f $to ]] && cmp -s "$from" "$to"; then
        return 0
    fi
    if [[ $MODE == plan ]]; then
        plan_file "$to" restore restore
        return
    fi
    ensure_dir "$parent" || return 1
    STAGE=$(mktemp -d "$parent/.dotfiles.XXXXXXXX") || return 1
    cp -pPR "$from" "$STAGE/entry" || return 1
    publish "$STAGE/entry" "$to" || return 1
    cleanup_stage
}

restore_snapshot() {
    local dir="$BACKUP_ROOT/$1" entry
    local -a entries=()
    if [[ ! $1 =~ ^[0-9]{8}_[0-9]{6}\.[[:alnum:]]{8}$ ]]; then
        fail "Use the run directory name printed by the installer."
        return 1
    fi
    validate_dir "$dir" || return 1
    if [[ ! -O $dir || -L $dir/manifest || ! -f $dir/manifest || ! -O $dir/manifest ||
          ! -r $dir/manifest || ! -s $dir/manifest ]] ||
       ! awk '!length || seen[$0]++ { exit 1 }' "$dir/manifest"; then
        fail "Invalid or missing backup manifest in $dir"
        return 1
    fi
    while IFS= read -r entry || [[ -n $entry ]]; do
        entries+=("$entry")
    done < "$dir/manifest" || return 1
    for entry in "${entries[@]}"; do
        restore_entry "$dir" "$entry" || return 1
    done
}

# Never infer ownership from a filename alone. Require an exact broken link
# to the corresponding module in this checkout. Keep a restorable snapshot.
prune_modules() {
    local dir="$HOME/.config/zsh/modules" link name target
    validate_dir "$dir" || return 1
    for link in "$dir"/[0-9][0-9]-*.zsh; do
        [[ -L $link && ! -e $link ]] || continue
        name=${link##*/}
        case "$name" in *.local.zsh|*$'\n'*|*$'\t'*) continue ;; esac
        target=$(readlink "$link") || return 1
        [[ $target == "$REPO/config/zsh/modules/$name" ]] || continue
        [[ ! -L $target && ! -e $target ]] || continue
        if [[ $MODE == plan ]]; then
            plan_file "$link" unlink unlink || return 1
        else
            backup_existing "$link" && unlink "$link" || return 1
            log "Removed broken link $link"
        fi
    done
}

run_recovery() {
    if [[ $MODE == apply ]]; then
        MODE=plan
        "$@" >/dev/null || return 1
        MODE=apply
    else
        log "Preview only. No writes or downloads."
    fi
    "$@"
}
