# shellcheck shell=bash
BACKUP_DIR=
BACKUP_ROOT="$HOME/.local/state/dotfiles/backups"

# Validate the destination and the backup path during preflight too.
plan_file() {
    local target=$1
    check_writable "${target%/*}" || return 1
    if [[ -e $target || -L $target ]]; then
        ensure_dir "$BACKUP_ROOT" && check_writable "$BACKUP_ROOT" || return 1
        missing "back up and $2 $target"
    else
        missing "$3 $target"
    fi
}

# Create one private snapshot per run, only when replacing an existing entry.
backup_existing() {
    local target=$1 relative=${1#"$HOME/"}
    if [[ -z $BACKUP_DIR ]]; then
        ensure_dir "$BACKUP_ROOT" || return 1
        BACKUP_DIR=$(mktemp -d "$BACKUP_ROOT/$(date +%Y%m%d_%H%M%S).XXXXXXXX") || return 1
        log "Backups: $BACKUP_DIR"
    fi
    local copy="$BACKUP_DIR/$relative"
    mkdir -p "${copy%/*}" || return 1
    # BSD cp needs -R with -P to preserve even broken symbolic links.
    cp -pPR "$target" "$copy" || return 1
    printf '%s\n' "$relative" >> "$BACKUP_DIR/manifest" || return 1
}

# Callers build a replacement in a private directory on the same volume.
# macOS mv -h replaces a link to a directory instead of writing through it.
publish() {
    local file=$1 target=$2
    if [[ -e $target || -L $target ]]; then
        if [[ ! -L $target && ( ! -f $target || ! -O $target || ! -w $target ) ]]; then
            fail "Cannot replace $target safely"
            return 1
        fi
        backup_existing "$target" || return 1
        if [[ $OSTYPE == darwin* ]]; then
            mv -fh "$file" "$target" || return 1
        else
            mv -fT "$file" "$target" || return 1
        fi
    else
        mv -n "$file" "$target" && [[ ! -e $file && ! -L $file ]] || return 1
    fi
    log "Installed $target"
}
