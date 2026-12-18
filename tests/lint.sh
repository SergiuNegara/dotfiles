#!/bin/bash
# Run directly to require ShellCheck, including on machines without Homebrew.
set -euo pipefail
unset CDPATH
cd "$(dirname "$0")/.."

if ! command -v shellcheck >/dev/null 2>&1; then
    printf '%s\n' 'ShellCheck is required for tests/lint.sh. Install it or add it to PATH.' >&2
    exit 127
fi

shellcheck --shell=bash bootstrap.sh lib/*.sh steps/*.sh tests/*.sh
echo 'Passed ShellCheck.'
