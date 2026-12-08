#!/usr/bin/env bash
# Install TPM and any @plugin repo that is not already cloned.
#
# tmux does not stop when `run '~/.tmux/plugins/tpm/tpm'` is missing. It prints
# "returned 127" only in the shell that sourced the config, then continues with
# no plugins. This script runs first and puts a real failure on the status line.

set -euo pipefail

conf_dir=$(cd "$(dirname "$0")" && pwd)
conf="$conf_dir/tmux.conf"

fail() {
	# Visible in the tmux status area, not only in the sourcing shell.
	tmux display-message -d 12000 "$*" 2>/dev/null || true
	echo "$*" >&2
	exit 1
}

plugins_dir=$(tmux show-environment -g TMUX_PLUGIN_MANAGER_PATH 2>/dev/null | cut -d= -f2- || true)
plugins_dir=${plugins_dir:-$HOME/.tmux/plugins/}
plugins_dir=${plugins_dir/#\~/$HOME}
plugins_dir=${plugins_dir%/}

mkdir -p "$plugins_dir"

if [[ ! -d "$plugins_dir/tpm/.git" ]]; then
	git clone --depth 1 https://github.com/tmux-plugins/tpm "$plugins_dir/tpm" \
		|| fail "could not clone TPM into $plugins_dir/tpm"
fi

# Plugin dir is the repo name: egel/tmux-gruvbox -> tmux-gruvbox.
mapfile -t plugin_names < <(awk '
	/^[[:space:]]*set(-option)?[[:space:]]+-g[[:space:]]+@plugin[[:space:]]+/ {
		gsub(/['\''"]/, "", $4)
		name = $4
		sub(/#.*$/, "", name)
		sub(/.*\//, "", name)
		sub(/\.git$/, "", name)
		if (name != "") print name
	}
' "$conf")

missing=0
for name in "${plugin_names[@]}"; do
	if [[ ! -d "$plugins_dir/$name" ]]; then
		missing=1
		break
	fi
done

if [[ "$missing" -eq 1 ]]; then
	if ! out=$("$plugins_dir/tpm/bin/install_plugins" 2>&1); then
		fail "plugin install failed: ${out:-unknown error}"
	fi
fi

for name in "${plugin_names[@]}"; do
	[[ -d "$plugins_dir/$name" ]] || fail "plugin still missing: $name"
done
