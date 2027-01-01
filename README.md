My dotfiles

# Installation

Install [chezmoi](https://www.chezmoi.io/install/)

```zsh
chezmoi init --apply git@github.com:alau/dotfiles.git
```

`chezmoi init` asks for an email address and whether the machine is
headless. Headless machines skip the desktop config listed in
`.chezmoiignore` and the sensors and Dropbox bootstrap scripts. Run
`chezmoi init` again after the prompts in `.chezmoi.toml.tmpl` change.

## Submodules

Prezto, zsh-autoswitch-virtualenv, vicious and nvm are git submodules, so
each is pinned to a commit and only changes when updated on purpose. From
the source directory (`chezmoi cd`):

```zsh
# Prezto, zsh-autoswitch-virtualenv or vicious: move to the latest upstream commit
git submodule update --remote external_dot_zprezto
git submodule update --init --recursive   # sync prezto's own submodules to its pins

# nvm: check out a release tag
git -C external_dot_nvm fetch --tags
git -C external_dot_nvm checkout v0.42.0

# Review what changed upstream, then commit and apply
git diff --submodule=log
git commit external_dot_zprezto -m "Update prezto"
chezmoi apply
```

The other submodule paths are `dot_zsh/external_zsh-autoswitch-virtualenv`
and `dot_config/awesome/external_vicious`. To limit exposure to a
compromised upstream release, prefer commits and tags that have been out
for a week or so, and read the log before committing.

## Migrating an existing machine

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
The mark stays until the agent's state changes. When a task turns `●`
while you're elsewhere, a notification says so; click it to go there.
`Mod+G` goes to the top `●` task on the current screen. Sessions started
with `wtc` or `ccs` report from the sandbox VM too, as long as they run
in the shared `~/repos` workspace.

`Mod+P` pins a window to the right edge of the screen: ⅓ wide (at most
1280px), full height, and kept on every task. One window is pinned at a
time, and columns make room for it. `Mod+P` on the pinned window, or any
other floating window, tiles it back into the current task.

The screen locks after 10 minutes idle and turns off a minute later.

Install by hand while trying it out (no Ansible yet):

```zsh
sudo dnf install niri fuzzel swaylock swayidle brightnessctl waybar xwayland-satellite jq mako inotify-tools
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
