#!/bin/bash
set -euo pipefail
unset CDPATH
cd "$(dirname "$0")/.."
for file in bootstrap.sh lib/*.sh steps/*.sh tests/*.sh; do
    /bin/bash -n "$file"
done
for file in config/zsh/init.zsh config/zsh/local.zsh.example config/zsh/modules/*.zsh; do
    /bin/zsh -dfn "$file"
done
echo 'Passed Bash and Zsh syntax checks.'
tests/bootstrap.sh
tests/restore.sh
tests/download.sh
tests/runtime.sh
tests/nvm.sh
