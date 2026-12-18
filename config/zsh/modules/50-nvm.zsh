# Oh My Zsh and other version managers may already have initialized NVM.
if ! whence nvm >/dev/null && [[ ${NVM_DIR:-$HOME/.nvm} == /* &&
                                 -f ${NVM_DIR:-$HOME/.nvm}/nvm.sh &&
                                 -r ${NVM_DIR:-$HOME/.nvm}/nvm.sh ]]; then
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  source "$NVM_DIR/nvm.sh"
fi
