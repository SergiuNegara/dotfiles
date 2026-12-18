# Nothing here runs until explicitly enabled in local.zsh.
function dotfiles_history {
  [[ -o interactive ]] || return 0
  : "${HISTFILE:=$HOME/.zsh_history}"
  (( HISTSIZE >= 50000 )) || HISTSIZE=50000
  (( SAVEHIST >= 50000 )) || SAVEHIST=50000
  setopt share_history hist_ignore_all_dups hist_ignore_space
}

function dotfiles_completion {
  [[ -o interactive ]] || return 0
  (( ${+functions[compdef]} )) && return 0
  # Keep compinit's usual directory and permission checks.
  autoload -Uz compinit && compinit
}

function dotfiles_pnpm {
  local dir=${PNPM_HOME:-$HOME/Library/pnpm}
  [[ $dir == /* && -d $dir ]] || return 0
  export PNPM_HOME="$dir"
  path+=("$dir")
  [[ ! -d $dir/bin ]] || path+=("$dir/bin")
}
