#!/bin/bash
# Installs plugins from nvim-pack-lock.json. Quits on VimEnter so the deferred plugin hooks run first.
nvim --headless '+autocmd VimEnter * ++once qa'
