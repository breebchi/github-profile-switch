#!/bin/sh
# Removes ghp: the line in ~/.zshrc / ~/.bashrc, ~/.config/ghp (script, gh wrapper, accounts file),
# and, if you say so, the settings `ghp link` wrote into repos. gh and its logged-in accounts are untouched.
set -e
dir=$HOME/.config/ghp
reg=$dir/linked

if [ -s "$reg" ]; then
  echo "Repos linked with ghp:"
  sed 's/^/  /' "$reg"
  echo "Kept as they are, they still work with plain gh (same account, name and email)."
  printf 'Unlink them instead? [y/N] '
  read -r ans
  case $ans in
  [yY]*)
    while read -r git_dir; do
      [ -d "$git_dir" ] || continue
      for key in ghp.account user.name user.email credential.https://github.com.helper; do
        git --git-dir="$git_dir" config --local --unset-all "$key" || true
      done
      echo "  unlinked $git_dir"
    done < "$reg"
    ;;
  esac
fi

stamp=$(date +%Y%m%d-%H%M%S)
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  [ -f "$rc" ] && grep -q -e '\.config/ghp/ghp\.sh' "$rc" || continue
  backup=$rc.before-ghp-uninstall-$stamp
  cp "$rc" "$backup"
  grep -v -e '\.config/ghp/ghp\.sh' -e '^# ghp: GitHub account picker' "$backup" > "$rc" || true
  echo "Removed ghp from $rc (backup: $backup)"
done

rm -rf "$dir"
echo "ghp uninstalled. Open a new terminal."
