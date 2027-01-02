# Dotfiles

The home directory and desktop this repo sets up, and the words it coins for
them. Terms used exactly as chezmoi, niri or other upstream tools define them
are left to their own docs.

## Dotfiles

**Worktree**:
A checkout of one branch of this repo, next to the bare repo in
`~/repos/dotfiles`.
_Avoid_: Track, checkout

**Main worktree**:
The worktree of `main`, and the only one ever applied to the home directory.

**Headless**:
Describes a machine without a desktop, which gets only the shell, editor
and agent config.
_Avoid_: Server

## Desktop

**Task**:
One piece of work, held in its own niri workspace with its terminals and
Firefox window. Tasks are ordered by priority, top first.
_Avoid_: Workspace

**Task label**:
The text the user gives a task when starting or renaming it. It may be empty.
_Avoid_: Task name

**Task id**:
The number that identifies a task for the whole session, through renames and
reordering.

**Finish**:
To end a task, closing its tiled windows. Its worktrees stay.
_Avoid_: Close, delete

**Docked**:
Connected to the ultrawide monitor.

**Side strip**:
One of the two 1280px regions at the left and right edges of the ultrawide
while docked. Slack sits in the left one.
_Avoid_: Fake screen

**Pin**:
The one window kept at the right edge of the screen on every task, in the
right side strip when docked.
_Avoid_: Pinned window
