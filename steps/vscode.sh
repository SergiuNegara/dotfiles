# shellcheck shell=bash
step_vscode() {
    local cli='Visual Studio Code.app/Contents/Resources/app/bin/code'
    if command -v code >/dev/null 2>&1; then
        log "The code command is already available"
    elif [[ -x $HOME/Applications/$cli || -x /Applications/$cli ]]; then
        log "Found the VS Code CLI in the application bundle"
    else
        log "VS Code not found. Its module will remain inactive until the app is installed."
    fi
    link_module 60-vscode.zsh
}
