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
git -C external_dot_nvm checkout v0.40.3

# Review what changed upstream, then commit and apply
git diff --submodule=log
git commit external_dot_zprezto -m "Update prezto"
chezmoi apply
```

The other submodule paths are `dot_zsh/external_zsh-autoswitch-virtualenv`
and `dot_config/awesome/external_vicious`. To limit exposure to a
compromised upstream release, prefer commits and tags that have been out
for a week or so, and read the log before committing.

## Dropbox

Install from [dropbox install page](https://www.dropbox.com/install-linux).

## Vimium

Copy the contents of `~/.vimium-ff` to the settings page of the plugin.

