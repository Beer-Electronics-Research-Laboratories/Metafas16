#!/usr/bin/env bash
# Install the ISE tasks globally for VS Code: symlinks, so edits in this repo take effect immediately.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
dst=$HOME/.config/Code/User/tasks.json
mkdir -p "$HOME/.local/bin" "$(dirname "$dst")"
if [[ -e $dst && ! -L $dst ]]; then
    echo "$dst already exists: merge $here/tasks.json into it by hand" >&2
    exit 1
fi
ln -sf "$here/ise-xst" "$HOME/.local/bin/ise-xst"
ln -sf "$here/ise-isim" "$HOME/.local/bin/ise-isim"
ln -sf "$here/ise-xise-sync" "$HOME/.local/bin/ise-xise-sync"
ln -sf "$here/tasks.json" "$dst"
echo "installed: ise-xst, ise-isim in ~/.local/bin; user tasks.json -> $here/tasks.json"

# status-bar Build/Test buttons (extension); reload the VS Code window afterwards
vsix=$(mktemp -d)/ise-tools.vsix
"$here/build_vsix.sh" "$vsix"
code --install-extension "$vsix" --force
