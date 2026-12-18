if ! whence mkcd >/dev/null; then
  function mkcd {
    if (( $# != 1 )) || [[ -z $1 ]]; then
      print -u2 -- 'Usage: mkcd DIRECTORY'
      return 2
    fi
    # Use the same directory for both commands, even when CDPATH is set.
    local dir=$1
    [[ $dir == /* ]] || dir="./$dir"
    command mkdir -p -- "$dir" && builtin cd -- "$dir"
  }
fi
