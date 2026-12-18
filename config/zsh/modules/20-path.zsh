# Keep the first occurrence of each directory and preserve existing precedence.
typeset -gU path PATH
for _dotfiles_dir in "$HOME/.local/bin" /opt/homebrew/bin /opt/homebrew/sbin; do
  if [[ -d $_dotfiles_dir ]]; then
    path+=("$_dotfiles_dir")
  fi
done
unset _dotfiles_dir
