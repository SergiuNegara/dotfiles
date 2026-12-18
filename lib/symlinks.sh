# shellcheck shell=bash
# STAGE is cleared after each operation or removed by the bootstrap exit trap.
STAGE=
cleanup_stage() {
    if [[ -n $STAGE ]]; then
        rm -rf -- "$STAGE" || return 1
        STAGE=
    fi
}

link_config() {
    local source="$REPO/config/zsh/$1" target="$HOME/.config/zsh/$1"
    local parent=${target%/*}
    if [[ ! -f $source || ! -r $source || -L $source ]]; then
        fail "Expected a readable file at $source"
        return 1
    fi
    ensure_dir "$parent" || return 1
    if [[ -L $target && $target -ef $source ]]; then
        log "Linked $target"
        return 0
    fi
    if [[ -e $target && ! -L $target ]] &&
       [[ ! -f $target || ! -O $target || ! -w $target || $target -ef $source ]]; then
        fail "Leaving conflicting path untouched: $target"
        return 1
    fi
    if [[ $MODE != apply ]]; then
        if [[ -e $target || -L $target ]]; then
            missing "back up and relink $target"
        else
            missing "link $target"
        fi
        return
    fi

    STAGE=$(mktemp -d "$parent/.dotfiles.XXXXXXXX") || return 1
    ln -s "$source" "$STAGE/link" || return 1
    publish "$STAGE/link" "$target" || return 1
    cleanup_stage
}

link_module() {
    link_config "modules/$1"
}
