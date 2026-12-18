# shellcheck shell=bash
# Reuse existing installations as-is. Only new installs use our pinned revisions.
install_project() (
    local project=$1 revision=$2 target=${3%/} entry=$4
    local parent=${target%/*} stage

    if [[ $target != /* ]]; then
        fail "Expected an absolute installation path for $project"
        return 1
    fi
    if [[ -f $target/$entry && -r $target/$entry ]]; then
        log "Using existing $project in $target"
        return 0
    fi
    if [[ -e $target || -L $target ]]; then
        fail "Leaving $target untouched. Could not read $entry there."
        return 1
    fi
    if [[ $target != "$HOME/"* ]]; then
        fail "Refusing to install $project outside HOME"
        return 1
    fi
    ensure_dir "$parent" && check_writable "$parent" || return 1
    if [[ $MODE != apply ]]; then
        missing "download $project at $revision into $target"
        return
    fi
    if ! command -v git >/dev/null 2>&1; then
        fail "Git is required to download $project"
        return 1
    fi

    # A private staging directory on the same filesystem keeps failed clones
    # out of the runtime search path. The cleanup trap is local to this subshell.
    stage=$(mktemp -d "$parent/.dotfiles-download.XXXXXXXX") || return 1
    trap 'rm -rf -- "$stage"' EXIT
    trap_signals
    # Prevent an inherited Git environment from redirecting the checkout.
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
    export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/usr/bin/false

    log "Downloading $project at $revision"
    # Keep commit history available for old pins and later fetches. Git only
    # needs the file contents for the pinned checkout.
    git clone --quiet --filter=blob:none --no-checkout \
        "https://github.com/$project.git" "$stage/repo" || return 1
    # A force-pushed branch or moved tag can leave a pin out of the clone.
    if ! git -C "$stage/repo" cat-file -e "$revision^{commit}" 2>/dev/null; then
        git -C "$stage/repo" fetch --quiet origin "$revision" || return 1
    fi
    # Before Git 2.46, lazy fetches ignore promisor.quiet. Give checkout
    # non-terminal stderr and replay diagnostics if verification fails.
    if ! git -C "$stage/repo" -c promisor.quiet=true checkout --quiet --detach "$revision" \
            2>"$stage/checkout.log" ||
       [[ $(git -C "$stage/repo" rev-parse HEAD) != "$revision" ]] ||
       [[ ! -f $stage/repo/$entry || ! -r $stage/repo/$entry ]]; then
        if [[ -s $stage/checkout.log ]]; then cat "$stage/checkout.log" >&2; fi
        fail "Could not prepare the pinned revision of $project"
        return 1
    fi
    if [[ -e $target || -L $target ]] ||
       ! mv -n "$stage/repo" "$target" || [[ -e $stage/repo ]]; then
        fail "Could not install $project at $target"
        return 1
    fi
    log "Installed $project in $target"
)
