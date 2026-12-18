#!/bin/bash
# macOS ships Bash 3.2. Keep setup independent of the interactive shell.
set -uo pipefail
umask 077
unset CDPATH
REPO=$(cd -P "$(dirname "$0")" && pwd -P) || exit 1

usage() {
    cat <<'USAGE'
Usage: ./bootstrap.sh [--dry-run | --check] [--interactive | --all | STEP ...]
No arguments preview --config --zshrc. Explicit steps apply changes by default.

  --config               Link init.zsh and core modules, including NVM detection
  --zshrc                Add the guarded hook to ~/.zshrc
  --vscode               Link the module for the VS Code app's bundled CLI
  --oh-my-zsh            Reuse or download Oh My Zsh
  --nvm                  Reuse or download NVM (no Node installation)
  --autosuggestions      Reuse or download zsh-autosuggestions and link its module
  --syntax-highlighting  Reuse or download zsh-syntax-highlighting and link its module

  --all                  Select every step, including optional downloads
  --interactive          Prompt for each step, defaulting to no
  --dry-run              Show planned actions without writes or downloads
  --check                Read-only check, returns 1 for pending changes or errors
  -h, --help             Show this help
USAGE
}

if [[ $# -eq 0 ]]; then set -- --dry-run; fi
MODE=apply
selected=
interactive=no
for option in "$@"; do
    case "$option" in
        -h|--help) usage; exit 0 ;;
        --check|--dry-run)
            if [[ $MODE != apply ]]; then
                printf '%s\n' "Choose one of --dry-run and --check." >&2
                exit 2
            fi
            if [[ $option == --check ]]; then MODE=check; else MODE=plan; fi ;;
        --interactive) interactive=yes ;;
        --all|--config|--zshrc|--oh-my-zsh|--nvm|--vscode|--autosuggestions|--syntax-highlighting)
            selected="$selected ${option#--}" ;;
        *) printf 'Unknown option: %s\n' "$option" >&2; usage >&2; exit 2 ;;
    esac
done

if [[ ${HOME:-} != /* || $HOME == */ || ! -d $HOME || -L $HOME ||
      $HOME/ == *'/../'* || $HOME/ == *'/./'* || $HOME == *'//'* ]]; then
    printf '%s\n' 'Expected an absolute, existing HOME directory without a trailing slash.' >&2
    exit 1
fi
for file in lib/{common,backup,symlinks,download}.sh steps/{config,zshrc,oh-my-zsh,nvm,vscode,plugins}.sh; do
    # shellcheck source=/dev/null
    source "$REPO/$file" || exit 1
done
trap cleanup_stage EXIT
trap_signals

# A fixed order also coalesces duplicate options. Activate the loader last.
steps=(config oh-my-zsh nvm vscode autosuggestions syntax-highlighting zshrc)
if [[ $interactive == yes ]]; then
    if [[ -n $selected ]]; then
        fail "Use --interactive by itself or with --dry-run or --check."
        exit 2
    fi
    usage
    for step in "${steps[@]}"; do
        printf 'Include --%s? [y/N] ' "$step"
        IFS= read -r answer || { fail "Input closed before selection finished."; exit 1; }
        case "$answer" in y|Y|[Yy][Ee][Ss]) selected="$selected $step" ;; esac
    done
    if [[ -z $selected ]]; then log "No steps selected."; exit 0; fi
elif [[ -z $selected ]]; then
    selected="config zshrc"
fi

is_selected() {
    [[ " $selected " == *" all "* || " $selected " == *" $1 "* ]]
}

# Keep individual steps independent, including on managed machines that use
# a manual hook. Warn once if a selected module would have no loader.
if ! is_selected config && [[ ! -r $HOME/.config/zsh/init.zsh ]]; then
    for step in zshrc nvm vscode autosuggestions syntax-highlighting; do
        if is_selected "$step"; then
            printf '%s\n' 'Warning: run --config to link the missing Zsh loader and core modules.' >&2
            break
        fi
    done
fi

run_steps() {
    local step result=0
    for step in "${steps[@]}"; do
        if is_selected "$step"; then
            if ! "step_${step//-/_}"; then
                fail "Step --$step failed."
                result=1
                if [[ $MODE == apply ]]; then break; fi
            fi
        fi
    done
    return "$result"
}

if [[ $MODE == apply ]]; then
    # Catch conflicts in later steps before changing any earlier ones.
    MODE=plan
    if ! run_steps >/dev/null; then
        fail "Preflight failed. No changes made."
        exit 1
    fi
    MODE=apply
elif [[ $MODE == plan ]]; then
    log "Preview only. No writes or downloads."
fi

run_steps || exit 1
case "$MODE" in
    apply) log "Done. Open a new Zsh session to load any changes." ;;
    check) log "Selected steps are up to date." ;;
esac
