# shellcheck shell=bash
step_nvm() {
    # https://github.com/nvm-sh/nvm/releases/tag/v0.42.0
    install_project nvm-sh/nvm 2c3c81460220c3164d991cfcd68f130dc85e25e2 \
        "${NVM_DIR:-$HOME/.nvm}" nvm.sh
}
