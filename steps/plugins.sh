# shellcheck shell=bash
install_plugin() {
    local name=$1 revision=$2 module=$3
    local custom=${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}
    local target="$HOME/.local/share/dotfiles/plugins/$name" dir

    # Match the runtime search order, including plugins installed independently.
    for dir in "$custom/plugins/$name" "$target" "/opt/homebrew/share/$name" "/usr/local/share/$name"; do
        if [[ $dir == /* && -f $dir/$name.zsh && -r $dir/$name.zsh ]]; then
            log "Using existing $name in $dir"
            link_module "$module"
            return
        fi
    done
    install_project "zsh-users/$name" "$revision" "$target" "$name.zsh" || return 1
    link_module "$module"
}

step_autosuggestions() {
    # https://github.com/zsh-users/zsh-autosuggestions/tree/v0.7.1
    install_plugin zsh-autosuggestions e52ee8ca55bcc56a17c828767a3f98f22a68d4eb \
        90-autosuggestions.zsh
}

step_syntax_highlighting() {
    # https://github.com/zsh-users/zsh-syntax-highlighting/tree/0.8.0
    install_plugin zsh-syntax-highlighting db085e4661f6aafd24e5acb5b2e17e4dd5dddf3e \
        99-syntax-highlighting.zsh
}
