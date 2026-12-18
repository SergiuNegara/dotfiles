# shellcheck shell=bash
# This file contains step names, one per line. Never source or eval it.
selection_dir="$HOME/.local/state/dotfiles"
selection_file="$selection_dir/selection"
saved=

is_selected() {
    [[ " $SELECTED " == *" all "* || " $SELECTED " == *" $1 "* ]]
}

read_selection() {
    local name
    saved=
    validate_dir "$selection_dir" || return 1
    if [[ -L $selection_file || ( -e $selection_file &&
          ( ! -f $selection_file || ! -O $selection_file || ! -r $selection_file ) ) ]]; then
        fail "Cannot safely read $selection_file"
        return 1
    fi
    [[ -f $selection_file ]] || return 0
    while IFS= read -r name || [[ -n $name ]]; do
        if [[ ! $name =~ ^[a-z-]+$ || " ${STEPS[*]} " != *" $name "* ]]; then
            fail "Unrecognized step in $selection_file"
            return 1
        fi
        saved="$saved $name"
    done < "$selection_file"
}

# Merge incremental installs. A managed or unavailable state directory must
# never prevent the independent offline configuration steps from working.
save_selection() {
    local name changed=no
    local -a combined=()
    read_selection || return 1
    for name in "${STEPS[@]}"; do
        if [[ " $saved " == *" $name "* ]]; then
            combined+=("$name")
        elif is_selected "$name"; then
            combined+=("$name")
            changed=yes
        fi
    done
    [[ $changed == yes ]] || return 0
    ensure_dir "$selection_dir" && check_writable "$selection_dir" || return 1
    STAGE=$(mktemp -d "$selection_dir/.selection.XXXXXXXX") || return 1
    printf '%s\n' "${combined[@]}" > "$STAGE/selection" || return 1
    mv -f "$STAGE/selection" "$selection_file" || return 1
    cleanup_stage
}
