# Collect under a fixed locale and normal Zsh glob options. Source at top level
# so declarations in modules and local.zsh have the same scope as in .zshrc.
() {
  emulate -L zsh
  local LC_ALL=C
  local root="$HOME/.config/zsh"
  # N permits empty groups. The - modifier follows links to regular files.
  typeset -ga _dotfiles_files=(
    "$root/local.early.zsh"
    "$root"/modules/[0-8][0-9]-*.zsh(N-.)
    "$root/local.zsh"
    "$root"/modules/9[0-9]-*.zsh(N-.)
  )
}

# The second argument is a function defined by the plugin, including when
# Oh My Zsh already loaded it. Search only existing local installations.
_dotfiles_load_plugin() {
  [[ -o interactive ]] || return 0
  (( ${+functions[$2]} )) && return 0

  local root file
  for root in "${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}/plugins" \
              "$HOME/.local/share/dotfiles/plugins" \
              /opt/homebrew/share /usr/local/share; do
    [[ $root == /* ]] || continue
    file="$root/$1/$1.zsh"
    if [[ -f $file && -r $file ]]; then
      source "$file"
      return
    fi
  done
}

for _dotfiles_file in "${_dotfiles_files[@]}"; do
  if [[ -f $_dotfiles_file && -r $_dotfiles_file ]]; then
    source "$_dotfiles_file"
  fi
done

unset _dotfiles_file _dotfiles_files
unfunction _dotfiles_load_plugin
