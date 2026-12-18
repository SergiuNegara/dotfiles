# shellcheck shell=bash
step_config() {
    local module name
    for module in "$REPO"/config/zsh/modules/[0-9][0-9]-*.zsh; do
        name=${module##*/}
        # Optional steps link these individually. Never link a machine override.
        case "$name" in
            60-vscode.zsh|90-autosuggestions.zsh|99-syntax-highlighting.zsh|*.local.zsh) continue ;;
            *$'\n'*|*$'\t'*) fail "Invalid module filename"; return 1 ;;
        esac
        link_module "$name" || return 1
    done
    # Publish the entry point last, once its modules are available.
    link_config init.zsh
}
