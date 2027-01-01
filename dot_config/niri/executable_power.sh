#!/bin/sh
# Power menu: hibernate, power off or quit niri. Escape in the menu cancels.
set -eu

choice=$(printf 'Hibernate\nPower off\nQuit niri\n' |
    fuzzel --dmenu --prompt 'power: ' --lines 3) || exit 0

case "$choice" in
    # Machines with only zram swap can't hibernate, so they suspend.
    Hibernate) swapon --show --noheadings | grep -qv zram && systemctl hibernate || systemctl suspend ;;
    "Power off") systemctl poweroff ;;
    "Quit niri") niri msg action quit --skip-confirmation ;;
esac
