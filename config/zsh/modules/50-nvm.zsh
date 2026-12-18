# Leave framework-provided NVM functions alone.
if whence nvm >/dev/null || [[ ${NVM_DIR:-$HOME/.nvm} != /* ||
      ! -f ${NVM_DIR:-$HOME/.nvm}/nvm.sh || ! -r ${NVM_DIR:-$HOME/.nvm}/nvm.sh ]]; then
  return 0
fi
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"

# Resolve ordinary local defaults with Zsh builtins. Let NVM handle anything
# ambiguous, including a missing version, instead of guessing another release.
_dotfiles_node_path() {
  emulate -L zsh
  setopt extendedglob
  local root="$NVM_DIR/versions/node" node=${commands[node]-}
  local spec=default file dir version depth
  if [[ $node == "$root"/v<->.<->.<->/bin/node && -x $node ]]; then
    # A subshell should inherit the parent's active version.
    dir=${node:h:h}
  else
    # Treat alias files as data. Only ordinary alias names and NVM's literal
    # lts/* file are valid. Bound the walk in case of an alias cycle.
    for (( depth=0; depth<12; ++depth )); do
      [[ $spec == 'lts/*' || $spec == (lts/|)[a-zA-Z0-9_-][a-zA-Z0-9_.-]# ]] || return 1
      file="$NVM_DIR/alias/$spec"
      [[ -f $file && -r $file ]] || break
      spec=$(<"$file")
    done
    (( depth < 12 )) || return 1
    case $spec in
      system) return 0 ;;
      node|stable) spec='' ;;
      *)
        spec=${spec#v}
        [[ $spec == <-> || $spec == <->.<-> || $spec == <->.<->.<-> ]] || return 1 ;;
    esac

    # Highest numeric match on complete version components (22.1 != 22.11).
    local candidate
    for candidate in "$root"/v<->.<->.<->(N-/nOn); do
      version=${candidate:t}
      if [[ -z $spec || $version == "v$spec" || $version == "v$spec".* ]]; then
        dir=$candidate
        break
      fi
    done
    [[ -n $dir && -f $dir/bin/node && -x $dir/bin/node ]] || return 1
    typeset -gU path PATH
    path=("$dir/bin" "${path[@]}")
  fi
  export NVM_BIN="$dir/bin" NVM_INC="$dir/include/node"
}

if [[ ${DOTFILES_NVM_MODE:-lazy} == eager ]] || ! _dotfiles_node_path; then
  unfunction _dotfiles_node_path
  # Do not forward the caller's positional arguments to NVM.
  () { source "$NVM_DIR/nvm.sh" }
  return
fi
unfunction _dotfiles_node_path

# Only NVM needs a shell function. Child processes can already run Node.
function nvm {
  [[ ${NVM_DIR:-} == /* && -f $NVM_DIR/nvm.sh && -r $NVM_DIR/nvm.sh ]] || return 1
  unfunction nvm
  source "$NVM_DIR/nvm.sh" --no-use || return 1
  (( ${+functions[nvm]} )) || return 1
  nvm "$@"
}
