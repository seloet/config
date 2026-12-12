#!/usr/bin/env bash
set -u

if ! choice=$(
  printf '%s\n' Shutdown Reboot Sleep Hibernate |
    fsel --dmenu --no-exec --only-match
); then
  exit 0
fi

case "$choice" in
  Shutdown) action=PowerOff ;;
  Reboot)   action=Reboot ;;
  Sleep)    action=Suspend ;;
  Hibernate) action=Hibernate ;;
  *) exit 0 ;;
esac

# Explicitly allow logind to request authentication from the graphical agent.
if ! busctl --system --allow-interactive-authorization=yes call \
  org.freedesktop.login1 /org/freedesktop/login1 \
  org.freedesktop.login1.Manager "$action" b true; then
  printf '\nPower action failed. See the error above.\n' >&2
  read -r -p 'Press Enter to close.' _ || true
  exit 1
fi
