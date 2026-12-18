# Discover the nearest .nvmrc without loading NVM for unrelated directories.
# NVM parses the file itself. Never source it or install a missing version.
function _dotfiles_project_node {
  [[ -z ${_dotfiles_switching:-} ]] || return 0
  local _dotfiles_switching=yes dir=$PWD
  while [[ $dir != / && ! -f $dir/.nvmrc ]]; do
    dir=${dir:h}
  done
  if [[ -f $dir/.nvmrc ]]; then
    [[ $dir != "${_dotfiles_project:-}" ]] || return 0
    if nvm use --silent; then
      typeset -g _dotfiles_project="$dir"
    else
      print -ru2 -- "Could not select an installed Node version for $dir/.nvmrc"
    fi
  elif [[ -n ${_dotfiles_project:-} ]]; then
    unset _dotfiles_project
    nvm use --silent default || print -ru2 -- 'NVM could not select the default Node version.'
  fi
  return 0
}

function dotfiles_auto_nvm {
  [[ -o interactive ]] && (( ${+functions[nvm]} )) || return 0
  autoload -Uz add-zsh-hook
  add-zsh-hook chpwd _dotfiles_project_node && _dotfiles_project_node
}
