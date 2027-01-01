My dotfiles

# Installation

Install [chezmoi](https://www.chezmoi.io/install/)

The source directory is a bare repo at `~/repos/dotfiles/.git` with one
worktree per branch next to it, the same layout as `wtclone` makes, so
several branches can be worked on at once. chezmoi applies the `main`
worktree, `~/repos/dotfiles/main`. [system-setup](https://github.com/alau/system-setup)
creates the bare repo and the `main` worktree; by hand it is:

```zsh
git clone --bare --single-branch --branch main git@github.com:alau/dotfiles.git ~/repos/dotfiles/.git
git -C ~/repos/dotfiles/.git config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
git -C ~/repos/dotfiles/.git config remote.origin.prune true
git -C ~/repos/dotfiles/.git fetch origin
git -C ~/repos/dotfiles/.git branch main --set-upstream-to=origin/main
git -C ~/repos/dotfiles/.git worktree add ~/repos/dotfiles/main main
git -C ~/repos/dotfiles/main submodule update --init --recursive
chezmoi init --source ~/repos/dotfiles/main --apply
```

`chezmoi init` asks for an email address and whether the machine is
headless. Headless machines skip the desktop config listed in
`.chezmoiignore` and the sensors and Dropbox bootstrap scripts. Run
`chezmoi init` again after the prompts in `.chezmoi.toml.tmpl` change.

Only `main` is applied to `$HOME`. Work on other branches happens in their
own worktrees (`wt switch -c <branch>`) and is checked without touching
`$HOME`; see `AGENTS.md`. Apply `main` after merging:

```zsh
git -C ~/repos/dotfiles/main pull
chezmoi apply
```

## Submodules

Prezto, zsh-autoswitch-virtualenv, vicious and nvm are git submodules, so
each is pinned to a commit and only changes when updated on purpose. From
a worktree (`~/repos/dotfiles/<branch>`):

```zsh
# Prezto, zsh-autoswitch-virtualenv or vicious: move to the latest upstream commit
git submodule update --remote external_dot_zprezto
git submodule update --init --recursive   # sync prezto's own submodules to its pins

# nvm: check out a release tag
git -C external_dot_nvm fetch --tags
git -C external_dot_nvm checkout v0.42.0

# Review what changed upstream, then commit
git diff --submodule=log
git commit external_dot_zprezto -m "Update prezto"
```

Then merge the branch and apply `main`.

The other submodule paths are `dot_zsh/external_zsh-autoswitch-virtualenv`
and `dot_config/awesome/external_vicious`. To limit exposure to a
compromised upstream release, prefer commits and tags that have been out
for a week or so, and read the log before committing.

## Migrating an existing machine

### From `~/.local/share/chezmoi` to `~/repos/dotfiles`

One-time steps for a machine whose source directory is still the chezmoi
default, `~/.local/share/chezmoi`:

1. Check that nothing in the old source directory is unpushed:

   ```zsh
   git -C ~/.local/share/chezmoi status
   git -C ~/.local/share/chezmoi log --branches --not --remotes --oneline
   ```

   The second command lists local commits that are on no remote branch.
   Push any branch you want to keep. Local branches are not carried over:
   they are deleted with the old directory in step 5.

2. Clone the bare repo and its `main` worktree. The `pre-start` hook in
   `.config/wt.toml` initializes the submodules if `wt` runs it; approve it
   when asked.

   ```zsh
   cd ~/repos && wtclone alau/dotfiles
   git submodule status --recursive   # no line should start with "-"
   ```

   If some do, the hook did not run; run
   `git submodule update --init --recursive` in `~/repos/dotfiles/main`.

3. Regenerate the chezmoi config from the new source directory. This
   writes `sourceDir` into `~/.config/chezmoi/chezmoi.toml`:

   ```zsh
   chezmoi init --source ~/repos/dotfiles/main
   chezmoi source-path   # should print ~/repos/dotfiles/main
   ```

4. Check the differences, then apply. The only expected ones are the
   `~/.config/nvim/nvim-pack-lock.json` symlink, which now points into
   `~/repos/dotfiles/main`, and, if the old source directory was behind
   `main`, the changes from this migration (the Neovim chezmoi watch and
   the Claude sandbox settings). Anything else was edited in `$HOME` and
   would be overwritten; bring it into the source first.

   ```zsh
   chezmoi diff
   chezmoi apply
   chezmoi diff   # should print nothing
   ```

5. Delete the old source directory and its local branches:

   ```zsh
   rm -rf ~/.local/share/chezmoi
   ```

6. Restart Neovim, so that the chezmoi watch picks up the new path, and
   restart Claude Code sessions, so that they pick up the new sandbox
   settings.

### Removing pyenv, zsh-nvm and the unused Neovim plugins

One-time steps for a machine set up before the removal of pyenv, zsh-nvm
and the unused Neovim plugins:

1. Run `chezmoi init` to answer the headless prompt.
2. Pull the changes and check out the new nvm submodule:

   ```zsh
   chezmoi update
   chezmoi git -- submodule update --init --recursive
   chezmoi apply
   ```

3. Delete `~/.pyenv`. The prezto python module loads pyenv for as long as it
   exists.
4. Remove the dropped Neovim plugins from disk. After `:restart`, only the
   plugins listed in `plugins.lua` are active, and `:packdel ++all` deletes
   the rest (not `:packdel!`, which deletes every plugin):

   ```vim
   :restart
   :packdel ++all
   ```

5. Reinstall the treesitter parsers. Their query directories are symlinks into
   the deleted packer copy of nvim-treesitter, and `update()` only rebuilds
   parsers whose pinned revision has changed, so the rest are left dangling
   and highlighting silently breaks:

   ```vim
   :lua require('nvim-treesitter').install(require('nvim-treesitter').get_installed(), {force = true}):wait(300000)
   ```

   Afterwards, every link in `~/.local/share/nvim/site/queries/` should
   point into `site/pack/core/opt/nvim-treesitter`.

## Dropbox

Install from [dropbox install page](https://www.dropbox.com/install-linux).

## Vimium

Copy the contents of `~/.vimium-ff` to the settings page of the plugin.

## niri

`~/.config/niri/config.kdl` is a trial Wayland session that runs alongside
awesome. Each workspace holds one task, and workspaces are ordered by
priority. Choose "niri" at the login screen; awesome stays the default.
`Mod+Shift+/` lists the bindings; the arrow keys work wherever hjkl does.

Each task is a workspace, and its terminals get the workspace id as
`TASK_ID`. `Mod+N` asks for a label and starts a task at the bottom with a
terminal and a Firefox window. `Mod+Shift+R` renames the task, and
`Mod+Shift+C` finishes it: its tiled windows close, with no confirmation,
and the workspace goes. Worktrees are left alone.

Links open in the Firefox window of the task they came from: the task in
`TASK_ID` for anything run from a task's terminal, otherwise the task on
screen. A task without a Firefox window gets a new one. `chezmoi apply`
makes `~/.config/niri/link.sh` the default browser for this; outside niri
it hands links straight to Firefox. If Firefox asks to be the default
browser, say no, or links stop following tasks.

Claude sessions in a task mark its name: `●` when an agent needs you
(it finished, or wants permission or an answer) and `◌` while one works.
The mark stays until the agent's state changes. `Mod+G` goes to the top `●` task on the current screen. Sessions started
with `wtc` or `ccs` report from the sandbox VM too, as long as they run
in the shared `~/repos` workspace.

`Mod+P` pins a window to the right edge of the screen: ⅓ wide (at most
1280px), full height, and kept on every task. One window is pinned at a
time, and columns make room for it. `Mod+P` on the pinned window, or any
other floating window, tiles it back into the current task.

The screen locks after 10 minutes idle and turns off a minute later.

Install by hand while trying it out (no Ansible yet):

```zsh
sudo dnf install niri fuzzel swaylock swayidle brightnessctl waybar xwayland-satellite jq inotify-tools
go install github.com/probeldev/niri-float-sticky@latest   # keeps floating windows on every task
```

### Ultrawide

Docked to the ultrawide, the laptop reserves 1280px strips on both sides,
the same split as awesome's fake screens. Slack floats in the left strip
and `Mod+P` pins a window to the right one. New columns are ⅓ of the center
so three fit. When the ultrawide is unplugged, Slack tiles back into the
current task. With the lid closed, niri turns the laptop panel off.

niri recognises the ultrawide by make, model and serial. Set `$ultrawide`
at the top of `dot_config/niri/config.kdl.tmpl` to the quoted name that
`niri msg outputs` prints for it while docked.

Anything specific to one machine, like the desktop's display arrangement,
goes in an unmanaged `~/.config/niri/local.kdl`.
