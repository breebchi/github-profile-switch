#!/bin/sh
# Copies ghp.sh to ~/.config/ghp and sources it from your shell rc. Safe to re-run.
set -e
dir=$HOME/.config/ghp
mkdir -p "$dir/bin"
cp "$(dirname "$0")/ghp.sh" "$dir/ghp.sh"
cp "$(dirname "$0")/gh" "$dir/bin/gh" && chmod +x "$dir/bin/gh"  # wrapper, put first on PATH by ghp.sh
case ${SHELL##*/} in zsh) rc=$HOME/.zshrc ;; *) rc=$HOME/.bashrc ;; esac
line="[ -f \"$dir/ghp.sh\" ] && . \"$dir/ghp.sh\""
grep -qF "$dir/ghp.sh" "$rc" 2>/dev/null || printf '\n# ghp: GitHub account picker\n%s\n' "$line" >> "$rc"
command -v gh >/dev/null || echo "Note: install the GitHub CLI first (brew install gh)."
echo "Installed. Open a new terminal, add accounts with 'gh auth login', then run 'ghp link' inside a repo (see README)."
