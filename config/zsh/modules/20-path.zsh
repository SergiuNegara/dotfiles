# Keep the first occurrence, including when local.zsh changes precedence.
typeset -gU path PATH

function dotfiles_path {
  emulate -L zsh
  local dir
  local -a dirs
  for dir in "$HOME/.local/bin" /opt/homebrew/bin /opt/homebrew/sbin; do
    [[ -d $dir ]] && dirs+=("$dir")
  done

  case $1 in
    append) path+=("${dirs[@]}") ;;
    prepend)
      # Keep an active Node version ahead of Homebrew. Ignore stale NVM_BIN.
      if [[ $NVM_BIN == /* && -d $NVM_BIN && -n ${path[(re)$NVM_BIN]} ]]; then
        dirs=("$NVM_BIN" "${dirs[@]}")
      fi
      path=("${dirs[@]}" "${path[@]}")
      ;;
    *) print -ru2 -- 'Usage: dotfiles_path append|prepend'; return 2 ;;
  esac
}

dotfiles_path append
