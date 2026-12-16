# Phomemo M832D — Linux driver & reverse engineering

Thermal label/A4 printer (210mm head, Jieli Technology firmware, USB `0483:5740`
printer-class → usblp, CUPS URI `usb:///M832?serial=1234567890ABCDEF`).

**Start with [notes.md](notes.md)** — hardware identity, XPP protocol framing,
firmware quirks, and the live install layout on the machine this drives.

## Layout

- `driver/` — CUPS filter + PPD + BLE backend (fork of
  [rdoming2/m832d-linux](https://github.com/rdoming2/m832d-linux)) with two
  local fixes:
  - **multi-page footer** — this firmware silently discards every page that
    isn't terminated by the full two-feed footer (`1b 64 02` twice); upstream
    emitted it only between pages, so 2-page jobs printed page 2 only while
    reporting success
  - **PPD paper sizes** — upstream `drv` shipped `MaxSize 216mm 0mm` →
    zero-height custom pages (Firefox always sends `Custom.WxH`) → empty-input
    filter failures; fixed to `MinSize 25mm 25mm` / `MaxSize 216mm 2000mm`
- `ppd/` — fixed compiled PPD (broken original kept for reference)
- `keepalive/` — systemd service that polls status every 5s and re-enables the
  CUPS queue when the printer reappears (works around the battery-brownout USB
  dropout ~12s after wake)
- `android-ref/` — vendor Android print service
  ([Mohtimad/m832-android-print](https://github.com/Mohtimad/m832-android-print)),
  source of the status-query semantics
- `debug-logs/` — evidence logs cited from notes.md (power, USB dropout)
- `filter-tree-backup/` — backup of the root-owned `/usr/local/lib/m832d/`
  filter tree as installed for cupsd

Both fixes are worth upstream PRs. See `docs/` under `driver/` for the
protocol and operations details.
