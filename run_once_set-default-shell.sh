#!/bin/bash
if [[ "$(getent passwd "$USER" | cut -d: -f7)" != */zsh ]]; then
  chsh -s /bin/zsh
fi
