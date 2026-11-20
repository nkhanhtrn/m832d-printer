#!/usr/bin/env bash
# M832D USB keepalive: ping the printer with its status query (same bytes the
# vendor Android app polls with) every 5s so its ~12s idle timer never fires.
# Skips pinging while CUPS jobs are queued/printing; re-enables queue on return.
LOG_TAG=m832d-keepalive
PING=$'\x1f\x11\x12\x1f\x11\x11'
DEV=/dev/usb/lp0
was_present=0
while true; do
  if [ -e "$DEV" ]; then
    if [ "$was_present" -eq 0 ]; then
      logger -t "$LOG_TAG" "printer appeared on $DEV; re-enabling queue"
      accept M832D 2>/dev/null; cupsenable M832D 2>/dev/null
      was_present=1
    fi
    if lpstat -o M832D 2>/dev/null | grep -q M832D; then
      : # job queued/active - do not interleave bytes
    else
      # status query; drain response so buffers stay clean
      printf "\x1f\x11\x12\x1f\x11\x11" > "$DEV" 2>/dev/null || true
      timeout 1 head -c 16 "$DEV" >/dev/null 2>&1 || true
    fi
  else
    was_present=0
  fi
  sleep 5
done
