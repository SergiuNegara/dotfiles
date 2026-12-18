# shellcheck shell=bash
# An optional module's basename after NN- is also its step name.
OPTIONAL_MODULES=(60-vscode.zsh 90-autosuggestions.zsh 99-syntax-highlighting.zsh)

link_optional() {
    local module
    for module in "${OPTIONAL_MODULES[@]}"; do
        if [[ ${module#*-} == "$1.zsh" ]]; then
            link_module "$module"
            return
        fi
    done
    fail "Missing module for --$1"
}

step_config() {
    local module name
    for module in "$REPO"/config/zsh/modules/[0-9][0-9]-*.zsh; do
        name=${module##*/}
        # Optional steps link these individually. Never link a machine override.
        [[ " ${OPTIONAL_MODULES[*]} " != *" $name "* ]] || continue
        case "$name" in
            *.local.zsh) continue ;;
            *$'\n'*|*$'\t'*) fail "Invalid module filename"; return 1 ;;
        esac
        link_module "$name" || return 1
    done
    # Publish the entry point last, once its modules are available.
    link_config init.zsh
}
