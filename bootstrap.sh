#!/bin/bash
# macOS ships Bash 3.2. Keep setup independent of the interactive shell.
set -uo pipefail
umask 077
unset CDPATH
REPO=$(cd -P "$(dirname "$0")" && pwd -P) || exit 1

usage() {
    cat <<'USAGE'
Usage: ./bootstrap.sh [--dry-run | --check] [--interactive | --all | --saved | STEP ...]
       ./bootstrap.sh [--dry-run] (--restore RUN | --prune)
No arguments preview saved steps (initially --config --zshrc). Explicit steps apply.

  --config               Link init.zsh and core modules, including NVM detection
  --zshrc                Add the guarded hook to ~/.zshrc
  --vscode               Link the module for the VS Code app's bundled CLI
  --oh-my-zsh            Reuse or download Oh My Zsh
  --nvm                  Reuse or download NVM (no Node installation)
  --autosuggestions      Reuse or download zsh-autosuggestions and link its module
  --syntax-highlighting  Reuse or download zsh-syntax-highlighting and link its module

  --restore RUN          Restore the files recorded in a backup directory
  --prune                Back up and remove broken module links to this checkout
  --saved                Repeat saved steps, including any selected downloads
  --all                  Select every step, including optional downloads
  --interactive          Prompt for each step, defaulting to no
  --dry-run              Show planned actions without writes or downloads
  --check                Read-only check, returns 1 for pending changes or errors
  -h, --help             Show this help
USAGE
}

if [[ $# -eq 0 ]]; then set -- --dry-run; fi
MODE=apply
SELECTED=
interactive=no
repeat_saved=no
recovery=
run_name=
while [[ $# -gt 0 ]]; do
    option=$1
    shift
    case "$option" in
        -h|--help) usage; exit 0 ;;
        --check|--dry-run)
            if [[ $MODE != apply ]]; then
                printf '%s\n' "Choose one of --dry-run and --check." >&2
                exit 2
            fi
            if [[ $option == --check ]]; then MODE=check; else MODE=plan; fi ;;
        --restore|--prune)
            if [[ -n $recovery ]]; then usage >&2; exit 2; fi
            recovery=prune_modules
            if [[ $option == --restore ]]; then
                if [[ $# == 0 ]]; then usage >&2; exit 2; fi
                recovery=restore_snapshot
                run_name=$1
                shift
            fi ;;
        --interactive) interactive=yes ;;
        --saved) repeat_saved=yes ;;
        --all|--config|--zshrc|--oh-my-zsh|--nvm|--vscode|--autosuggestions|--syntax-highlighting)
            SELECTED="$SELECTED ${option#--}" ;;
        *) printf 'Unknown option: %s\n' "$option" >&2; usage >&2; exit 2 ;;
    esac
done

if [[ ${HOME:-} != /* || $HOME == */ || ! -d $HOME || -L $HOME ||
      $HOME/ == *'/../'* || $HOME/ == *'/./'* || $HOME == *'//'* ]]; then
    printf '%s\n' 'Expected an absolute, existing HOME directory without a trailing slash.' >&2
    exit 1
fi
for file in lib/{common,backup,symlinks,download,selection,recovery}.sh steps/{config,zshrc,oh-my-zsh,nvm,vscode,plugins}.sh; do
    # shellcheck source=/dev/null
    source "$REPO/$file" || exit 1
done
trap cleanup_stage EXIT
trap_signals
if [[ -n $recovery ]]; then
    if [[ $MODE == check || -n $SELECTED || $interactive == yes || $repeat_saved == yes ]]; then
        fail "Recovery commands can be combined only with --dry-run."
        exit 2
    fi
    run_recovery "$recovery" "$run_name"
    exit $?
fi

# A fixed order also coalesces duplicate options. Activate the loader last.
STEPS=(config oh-my-zsh nvm vscode autosuggestions syntax-highlighting zshrc)
if [[ $repeat_saved == yes && ( $interactive == yes || -n $SELECTED ) ]]; then
    fail "Use --saved without other step selectors."
    exit 2
fi
if [[ $interactive == yes ]]; then
    if [[ -n $SELECTED ]]; then
        fail "Use --interactive by itself or with --dry-run or --check."
        exit 2
    fi
    usage
    for step in "${STEPS[@]}"; do
        printf 'Include --%s? [y/N] ' "$step"
        IFS= read -r answer || { fail "Input closed before selection finished."; exit 1; }
        case "$answer" in y|Y|[Yy][Ee][Ss]) SELECTED="$SELECTED $step" ;; esac
    done
    if [[ -z $SELECTED ]]; then log "No steps selected."; exit 0; fi
elif [[ -z $SELECTED ]]; then
    read_selection || exit 1
    if [[ $repeat_saved == yes && -z $saved ]]; then
        fail "No saved steps. Choose steps explicitly first."
        exit 1
    fi
    SELECTED=${saved:-"config zshrc"}
fi

printf 'Selected steps'
for step in "${STEPS[@]}"; do
    if is_selected "$step"; then printf ' --%s' "$step"; fi
done
printf '\n'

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
    for step in "${STEPS[@]}"; do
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
    apply)
        if ! save_selection; then
            printf '%s\n' 'Warning: could not save steps. Use explicit flags with --check.' >&2
        fi
        log "Done. Open a new Zsh session to load any changes." ;;
    check) log "Selected steps are up to date." ;;
esac
