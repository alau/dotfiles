# Working on the dotfiles

This repo is the chezmoi source directory. It lives as a bare repo at
`~/repos/dotfiles/.git` with one worktree per branch next to it, and
chezmoi's `sourceDir` points at the `main` worktree, `~/repos/dotfiles/main`.
There is only one `$HOME`, so only `main` is ever applied to it.

## Rules

- Work in your own worktree (`wt switch -c <branch>`), never in `main`.
- Never run `chezmoi apply` against the real home directory from a branch
  worktree, and never run `chezmoi init` from one. Either would replace
  what another worktree or the user has applied.
- `main` is applied by the user after a branch is merged.

## Checking your changes

Pass `--source` to point chezmoi at your worktree, and render into a scratch
directory instead of `$HOME`:

```zsh
wt=$(git rev-parse --show-toplevel)

# What would change in the real home directory (read-only)
chezmoi diff --source "$wt"

# Render the whole home directory into a scratch directory
mkdir -p "$TMPDIR/home"
chezmoi apply --source "$wt" --destination "$TMPDIR/home" --exclude scripts
```

`--exclude scripts` skips the `run_*` scripts, which act on the machine,
not on the destination directory.

`chezmoi diff --source` always shows the `~/.config/nvim/nvim-pack-lock.json`
symlink, because its target is the source directory. Ignore that one.

## Submodules

The `external_*` directories are git submodules that chezmoi copies as-is.
`wt switch -c` initializes them through the `pre-start` hook in
`.config/wt.toml`. For a worktree made any other way, run:

```zsh
git submodule update --init --recursive
```
