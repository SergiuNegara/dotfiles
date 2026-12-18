# Use the bundled CLI without creating a link in a system directory.
if ! whence code >/dev/null; then
  for _dotfiles_app in "$HOME/Applications" /Applications; do
    _dotfiles_cli="$_dotfiles_app/Visual Studio Code.app/Contents/Resources/app/bin"
    if [[ -f $_dotfiles_cli/code && -x $_dotfiles_cli/code ]]; then
      path+=("$_dotfiles_cli")
      break
    fi
  done
  unset _dotfiles_app _dotfiles_cli
fi
