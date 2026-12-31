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

## Dropbox

Install from [dropbox install page](https://www.dropbox.com/install-linux).

## Vimium

Copy the contents of `~/.vimium-ff` to the settings page of the plugin.

