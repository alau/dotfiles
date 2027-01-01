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
`Mod+Shift+/` lists the bindings; the arrow keys work wherever hjkl does.

Install by hand while trying it out (no Ansible yet):

```zsh
sudo dnf install niri fuzzel swaylock waybar xwayland-satellite jq
go install github.com/probeldev/niri-float-sticky@latest   # keeps floating windows on every task
```

### Ultrawide

The ultrawide reserves 1280px strips on both sides, the same split as
awesome's fake screens. Slack floats in the left strip and `Mod+P` pins a
window to the right one. New columns are ⅓ of the center so three fit. The
output name differs per machine, so this goes in an unmanaged
`~/.config/niri/local.kdl`. `niri msg outputs` prints the name to use:

```kdl
output "DP-1" {
    layout {
        default-column-width { proportion 0.33333; }
        struts {
            left 1280
            right 1280
        }
    }
}

// Only here: on other screens Slack tiles like any other window.
window-rule {
    match app-id="(?i)^slack$"
    open-floating true
    default-floating-position x=0 y=0 relative-to="top-left"
    default-column-width { fixed 1280; }
    default-window-height { proportion 1.0; }
}
```

### What to check

1. The number row, `Mod+:`/`Mod+,` and hjkl all feel right for moving
   between and reordering tasks.
2. `Mod+P` pins to about a third of the laptop screen, and 1280px on the
   ultrawide.
3. The CPU and memory sparklines are readable at a glance.
4. `Mod+Escape` locks, and `Mod+Shift+Escape` offers hibernate, power off
   and quit.
5. Slack and a pinned window stay in their strips on the ultrawide while
   you switch tasks, with no noticeable flicker or lag.

Things the config guesses at, and their fallbacks:

- Slack's floating position is relative to the working area. If struts
  shrink that area, Slack lands inside the center and needs a negative `x`.
- `pin.sh` assumes the tile position it reads is measured from the output's
  left edge. If pinned windows land a strip off, that's wrong.
- `width.sh` lets niri wrap around at the ends and then steps back, so the
  column briefly flashes to the other end. It waits up to 0.5s for the
  window to resize; a slower app keeps the wrapped width.
- Every floating window is sticky, so dialogs follow you while open.
- The docs say left and right struts let the neighbouring column peek out.
  That can clutter the strips.
- If niri-float-sticky lags, try `nirius toggle-follow-mode`.
- Slack counts as a window on whatever workspace it follows you to. A task
  whose last window you close only disappears once you switch away from it.
- The Slack rule in `local.kdl` applies to every screen attached to that
  machine, not just the ultrawide.
