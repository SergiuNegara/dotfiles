# shellcheck shell=bash
step_oh_my_zsh() {
    # https://github.com/ohmyzsh/ohmyzsh/commit/00c141115932577ef6b619e18e9238bf3ffdb283
    install_project ohmyzsh/ohmyzsh 00c141115932577ef6b619e18e9238bf3ffdb283 \
        "${ZSH:-$HOME/.oh-my-zsh}" oh-my-zsh.sh
}
