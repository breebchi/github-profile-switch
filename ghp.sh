# ghp: pick which GitHub account gh + git use (zsh or bash).
#   ghp [login]               this terminal only (gone when the terminal closes)
#   ghp -d [login]            default for every terminal (gh auth switch + git config --global)
#   ghp link [path] [login]   pin a repo (and its worktrees) to an account, everywhere
#   ghp unlink [path]         undo `ghp link`
# Accounts come from `gh auth login` (run it once per account).
# Optional overrides in ~/.config/ghp/accounts, one per line:  <login> <email> [Name]

_ghp_pick() {  # sets $u in the caller; menu unless a login is given
  local accounts
  if [ -n "$1" ]; then u=$1; return; fi  # a bad login fails later at `gh auth token`
  accounts=$(env -u GH_TOKEN -u GITHUB_TOKEN gh auth status -h github.com 2>&1 | sed -n 's/.*Logged in to github.com account \([^ ]*\).*/\1/p')
  [ -n "$accounts" ] || { echo "ghp: no accounts found, run: gh auth login" >&2; return 1; }
  local PS3="account? "
  select u in $(printf '%s\n' "$accounts"); do [ -n "$u" ] && break; done
  [ -n "$u" ]  # Ctrl-D
}

_ghp_identity() {  # sets $token $name $email for $u in the caller
  local conf=${GHP_ACCOUNTS:-$HOME/.config/ghp/accounts} line id info pname pemail
  token=$(gh auth token -h github.com --user "$u") || return
  # accounts file, then public GitHub profile, then noreply address
  line=$(grep "^${u}[[:space:]]" "$conf" 2>/dev/null | head -1)
  email=$(printf '%s\n' "$line" | awk '{print $2}')
  name=$(printf '%s\n' "$line" | awk '{$1=$2=""; sub(/^ +/, ""); print}')
  if [ -z "$email" ] || [ -z "$name" ]; then
    info=$(GHP_NO_WRAP=1 GH_TOKEN=$token gh api user --jq '"\(.id)|\(.name // "")|\(.email // "")"' 2>/dev/null)
    [ -n "$info" ] || echo "ghp: couldn't read $u's GitHub profile, using fallback identity" >&2
    IFS='|' read -r id pname pemail <<< "$info"
    [ -n "$name" ] || name=${pname:-$u}
    [ -n "$email" ] || email=${pemail:-${id:+$id+}$u@users.noreply.github.com}
  fi
}

_ghp_export() {
  export GH_TOKEN=$token
  export GIT_AUTHOR_NAME="$name" GIT_COMMITTER_NAME="$name"
  export GIT_AUTHOR_EMAIL="$email" GIT_COMMITTER_EMAIL="$email"
}

ghp() {
  local u token name email dir gh_bin key git_dir reg=$HOME/.config/ghp/linked
  case $1 in
  link)
    dir=${2:-.}
    [ -n "$2" ] && [ -z "$3" ] && [ ! -d "$2" ] && { dir=.; set -- link . "$2"; }  # `ghp link <login>`
    git -C "$dir" rev-parse --git-dir >/dev/null 2>&1 || { echo "ghp: $dir is not a git repo" >&2; return 1; }
    _ghp_pick "$3" && _ghp_identity || return
    # absolute path of the real gh (not ghp's wrapper), so IDEs without Homebrew on PATH can push too
    gh_bin=$(printf '%s\n' "$PATH" | tr : '\n' | grep -v '/\.config/ghp/bin$' |
      while read -r d; do [ -x "$d/gh" ] && { echo "$d/gh"; break; }; done)
    [ -n "$gh_bin" ] || { echo "ghp: gh not found in PATH" >&2; return 1; }
    key=credential.https://github.com.helper
    git -C "$dir" config --local ghp.account "$u"
    git -C "$dir" config --local user.name "$name"
    git -C "$dir" config --local user.email "$email"
    git -C "$dir" config --local --unset-all "$key" 2>/dev/null
    git -C "$dir" config --local --add "$key" ''  # drop helpers inherited from global config
    git -C "$dir" config --local --add "$key" "!GH_TOKEN=\$('$gh_bin' auth token -h github.com --user $u) '$gh_bin' auth git-credential"
    # remember the repo (its shared .git dir, so worktrees count once) for uninstall.sh
    git_dir=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir)
    grep -qxF "$git_dir" "$reg" 2>/dev/null || echo "$git_dir" >> "$reg"
    echo "$(git -C "$dir" rev-parse --show-toplevel) → $u <$email>"
    _ghp_last_pwd=; _ghp_auto
    ;;
  unlink)
    dir=${2:-.}
    git -C "$dir" config --local ghp.account >/dev/null || { echo "ghp: ${2:-this repo} is not linked" >&2; return 1; }
    for key in ghp.account user.name user.email credential.https://github.com.helper; do
      git -C "$dir" config --local --unset-all "$key"
    done
    git_dir=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir)
    [ -f "$reg" ] && { grep -vxF "$git_dir" "$reg" > "$reg.tmp"; mv "$reg.tmp" "$reg"; }
    echo "$(git -C "$dir" rev-parse --show-toplevel) unlinked"
    _ghp_last_pwd=; _ghp_auto
    ;;
  -d)
    _ghp_pick "$2" && _ghp_identity || return
    env -u GH_TOKEN -u GITHUB_TOKEN gh auth switch -h github.com --user "$u" >/dev/null || return
    git config --global user.name "$name"
    git config --global user.email "$email"
    # Drop per-terminal overrides so this terminal follows the new default (unless in a linked repo).
    unset GH_TOKEN GIT_AUTHOR_NAME GIT_COMMITTER_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_EMAIL _ghp_auto_acct
    echo "default gh/git → $u <$email> (all terminals)"
    _ghp_last_pwd=; _ghp_auto
    ;;
  *)
    _ghp_pick "$1" && _ghp_identity || return
    _ghp_export
    echo "gh/git → $u <$email> (this terminal)"
    ;;
  esac
}

# Entering a linked repo switches this terminal's gh to its account; leaving restores what it had before.
# Identity comes from the repo's own config, so this needs no network calls.
_ghp_auto() {
  [ "$PWD" = "${_ghp_last_pwd-}" ] && return
  _ghp_last_pwd=$PWD
  local want v p u token name email
  want=$(git config --local ghp.account 2>/dev/null)
  [ "$want" = "${_ghp_auto_acct-}" ] && return
  if [ -z "${_ghp_auto_acct-}" ]; then  # entering from an unlinked place: remember it
    for v in GH_TOKEN GIT_AUTHOR_NAME GIT_COMMITTER_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_EMAIL; do
      eval "_ghp_prev_$v=\${$v-}"
    done
  fi
  if [ -n "$want" ]; then
    token=$(gh auth token -h github.com --user "$want") || return
    name=$(git config --local user.name) email=$(git config --local user.email)
    _ghp_export
    _ghp_auto_acct=$want
    echo "ghp: linked repo → $want" >&2
  else
    for v in GH_TOKEN GIT_AUTHOR_NAME GIT_COMMITTER_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_EMAIL; do
      eval "p=\${_ghp_prev_$v-}"
      if [ -n "$p" ]; then export "$v=$p"; else unset "$v"; fi
      unset "_ghp_prev_$v"
    done
    unset _ghp_auto_acct
  fi
}

if [ -n "${ZSH_VERSION-}" ]; then
  autoload -Uz add-zsh-hook && add-zsh-hook chpwd _ghp_auto
elif [ -n "${BASH_VERSION-}" ]; then
  case ${PROMPT_COMMAND-} in *_ghp_auto*) ;; *) PROMPT_COMMAND="_ghp_auto${PROMPT_COMMAND:+;$PROMPT_COMMAND}" ;; esac
fi
_ghp_auto

# gh wrapper: makes gh follow linked repos even where the hook above never ran (scripts, tools
# started from this shell). Exported, so child processes inherit it.
case :$PATH: in *:$HOME/.config/ghp/bin:*) ;; *) export PATH="$HOME/.config/ghp/bin:$PATH" ;; esac
