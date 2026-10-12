# ghp: switch between GitHub accounts

Use this if you have more than one GitHub account (say, personal and work) logged in with `gh`.
`ghp` decides which one `gh`, `git push`/`pull`, and your commits use.

## Install

Requires the [GitHub CLI](https://cli.github.com) 2.40+ and zsh or bash.

```sh
sh install.sh
gh auth login        # once per account (run again to add a second one)
gh auth setup-git    # once, so HTTPS git uses gh's credentials
```

Open a new terminal afterwards.

## Link a repo to an account (most people only need this)

```
$ cd ~/code/company-repo
$ ghp link
1) personal-login
2) work-login
account? 2
/Users/you/code/company-repo → work-login <you@company.com>
```

From then on that repo, and every worktree of it, always uses that account. This applies to commits
and pushes from any terminal or IDE, and to `gh` in your terminal, which switches when you `cd` in
and back when you `cd` out.

```
ghp link work-login               # current repo, skip the menu
ghp link ~/code/other work-login  # another repo
ghp unlink                        # undo (removes user.name/email and the credential setting ghp added)
```

`gh` follows the link through a small wrapper that `install.sh` puts first on your `PATH`
(`~/.config/ghp/bin/gh`). Scripts and tools started from your terminal use it too; a process that
never loads your shell config (cron, a Dock-launched app) gets plain `gh`.

`ghp link` writes all of this into the repo's own `.git/config`. That file isn't pushed, so a fresh
clone needs `ghp link` again.

## Switch outside linked repos

```
ghp              # pick an account for this terminal only
ghp work-login   # same, skip the menu
ghp -d           # pick the default account for every terminal (gh auth switch + git config --global)
```

Linked repos always use their own account, whatever you pick here.

## Commit name and email

The name and email come from your public GitHub profile. If the profile doesn't show
them, ghp uses your `…@users.noreply.github.com` address. To set them yourself, add lines to
`~/.config/ghp/accounts` **before** running `ghp link`:

```
work-login  you@company.com  Your Name
```

## Uninstall

```sh
sh uninstall.sh
```

It removes the `ghp` line from `~/.zshrc` / `~/.bashrc` (saving the old file as e.g. `~/.zshrc.before-ghp-uninstall-20261012-143000`) and deletes
`~/.config/ghp`, which holds the script, the `gh` wrapper and the accounts file. It then lists the
repos you linked and asks whether to unlink them. If you keep them, they go on working with plain
`gh`, using the same account, name and email. `gh` and its logged-in accounts are not touched.

If you just delete `~/.config/ghp` instead, nothing breaks: new terminals start normally and linked
repos keep working. Only the line in your rc file and the repo settings stay behind.

## License

MIT, see [LICENSE](LICENSE).
