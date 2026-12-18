# shellcheck shell=bash
# Keep the hook literal. Do not expand variables from the installer environment.
zsh_hook() {
    cat <<'ZSH'
# >>> dotfiles >>>
if [[ -r "$HOME/.config/zsh/init.zsh" ]]; then
    source "$HOME/.config/zsh/init.zsh"
fi
# <<< dotfiles <<<
ZSH
}

# Only a brand-new .zshrc gets framework defaults. Existing templates own their
# theme, plugins and update preferences.
new_zshrc() {
    cat <<'ZSH'
if [[ ${ZSH:-$HOME/.oh-my-zsh} == /* &&
      -f ${ZSH:-$HOME/.oh-my-zsh}/oh-my-zsh.sh &&
      -r ${ZSH:-$HOME/.oh-my-zsh}/oh-my-zsh.sh ]]; then
    export ZSH="${ZSH:-$HOME/.oh-my-zsh}"
    ZSH_THEME="robbyrussell"
    plugins=(git)
    zstyle ':omz:update' mode disabled
    source "$ZSH/oh-my-zsh.sh"
fi
ZSH
}

hook_state() {
    # Only an exact single block counts as ours. Refuse to add a second
    # invocation next to a manual source line or a partially edited block.
    EXPECTED_HOOK="$(zsh_hook)" awk '
        /# >>> dotfiles >>>/ { starts++; inside=1 }
        inside { block = block (block == "" ? "" : "\n") $0 }
        /# <<< dotfiles <<</ { ends++; inside=0 }
        !inside && /^[[:space:]]*[^#[:space:]]/ && /zsh\/init\.zsh/ { manual=1 }
        END {
            if (!starts && !ends && !manual) print "absent"
            else if (starts == 1 && ends == 1 && !manual && block == ENVIRON["EXPECTED_HOOK"]) print "present"
            else print "conflict"
        }
    ' "$1"
}

step_zshrc() {
    local rc="$HOME/.zshrc"
    if [[ ${ZDOTDIR:-$HOME} != "$HOME" || -L $rc ||
          ( -e $rc && ( ! -f $rc || ! -O $rc || ! -r $rc ) ) ]]; then
        fail "Custom ZDOTDIR, symlink or unmanaged .zshrc. See docs/installation.md for the manual hook."
        return 1
    fi
    if [[ -f $rc ]]; then
        case "$(hook_state "$rc")" in
            present) log "Hook already present in $rc"; return 0 ;;
            absent) ;;
            *) fail "Review the existing hook in $rc. No changes made to this file."; return 1 ;;
        esac
        if [[ ! -w $rc ]]; then
            fail "Leaving read-only $rc untouched. See docs/installation.md for the manual hook."
            return 1
        fi
    fi
    if [[ $MODE != apply ]]; then
        if [[ -f $rc ]] && ! /bin/zsh -dfn "$rc" 2>/dev/null; then
            fail "Zsh could not parse $rc. See docs/installation.md for the manual hook."
            return 1
        fi
        plan_file "$rc" "append the hook to" create
        return
    fi

    STAGE=$(mktemp -d "$HOME/.dotfiles.XXXXXXXX") || return 1
    local next="$STAGE/zshrc"
    if [[ -f $rc ]]; then
        cp -p "$rc" "$next" || return 1
    else
        new_zshrc > "$next" || return 1
    fi
    printf '\n' >> "$next" && zsh_hook >> "$next" || return 1
    if ! /bin/zsh -dfn "$next" 2>/dev/null; then
        fail "Zsh could not parse the proposed .zshrc. Leaving the original untouched."
        return 1
    fi
    publish "$next" "$rc" || return 1
    cleanup_stage
}
