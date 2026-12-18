# Leave an existing NVM installation initialized by the shell framework alone.
if whence nvm >/dev/null || [[ ${NVM_DIR:-$HOME/.nvm} != /* ||
      ! -f ${NVM_DIR:-$HOME/.nvm}/nvm.sh || ! -r ${NVM_DIR:-$HOME/.nvm}/nvm.sh ]]; then
  return 0
fi

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ ${DOTFILES_NVM_MODE:-lazy} == eager ]]; then
  source "$NVM_DIR/nvm.sh"
  return
fi

# Called without arguments so NVM never sees flags intended for a Node tool.
# Remove only our own functions, including before a failed initialization.
function _dotfiles_load_nvm {
  local _tool
  for _tool in nvm node npm npx corepack pnpm yarn; do
    if [[ ${functions[$_tool]-} == *'_dotfiles_load_nvm &&'* ]]; then
      unfunction "$_tool"
    fi
  done
  unfunction _dotfiles_load_nvm
  # A hook may have changed NVM_DIR since startup. Never source a relative path.
  [[ ${NVM_DIR:-} == /* && -f $NVM_DIR/nvm.sh && -r $NVM_DIR/nvm.sh ]] || return 1
  source "$NVM_DIR/nvm.sh" || return 1
  (( ${+functions[nvm]} ))
}

# Names are fixed literals. Forward positional arguments without reparsing them.
() {
  local tool
  for tool in nvm node npm npx corepack pnpm yarn; do
    (( ${+aliases[$tool]} || ${+functions[$tool]} )) && continue
    functions[$tool]='_dotfiles_load_nvm && '"$tool"' "$@"'
  done
}
