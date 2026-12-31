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

## Dropbox

Install from [dropbox install page](https://www.dropbox.com/install-linux).

## Vimium

Copy the contents of `~/.vimium-ff` to the settings page of the plugin.

## niri (spike)

`~/.config/niri/config.kdl` is a trial Wayland session that runs alongside
awesome. Each workspace holds one task, and workspaces are ordered by
priority. Choose "niri" at the login screen; awesome stays the default.

Install by hand while trying it out (no Ansible yet):

```zsh
sudo dnf install niri fuzzel swaylock xwayland-satellite
go install github.com/probeldev/niri-float-sticky@latest   # keeps Slack on every workspace
```

### Ultrawide

The ultrawide reserves 1280px strips on both sides, the same split as
awesome's fake screens. Slack floats in the left strip. The output name
differs per machine, so this goes in an unmanaged `~/.config/niri/local.kdl`.
`niri msg outputs` prints the name to use:

```kdl
output "DP-1" {
    layout {
        struts {
            left 1280
            right 1280
        }
    }
}
```

### Keys

`Mod+Shift+/` shows every binding. The ones that differ from awesome:

| Keys | Action |
|---|---|
| `Mod+* [ = ( { }` | Go to task 1-6 |
| `Mod+Shift+Left/Right` | Move the current task up/down in priority |
| `Mod+O` | Overview of all tasks |
| `Mod+Space` | Cycle column width (⅓, ½, ⅔, full) |
| `Mod+V` | Toggle floating |

### What to check

1. Switching task with one key leaves Slack visible, with no noticeable
   flicker or lag.
2. Three ⅓-width columns fit between the ultrawide's strips.
3. Moving tasks up and down works, and closing a task's last window makes
   the tasks below shift up.
4. The custom Dvorak layout and the keys above work.
5. You can work in it for a few days.

Things the config guesses at, and their fallbacks:

- Slack's floating position is relative to the working area. If struts
  shrink that area, Slack lands inside the center and needs a negative `x`.
- The docs say left and right struts let the neighbouring column peek out.
  That can clutter the right strip.
- If niri-float-sticky lags, try `nirius toggle-follow-mode`.
- Slack counts as a window on whatever workspace it follows you to. A task
  whose last window you close only disappears once you switch away from it.
- Slack also floats on the laptop and dual-display setups. A real config
  needs to handle that per output.
