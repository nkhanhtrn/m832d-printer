# Phomemo M832D — reverse engineering & Linux setup notes

Thermal label/A4 printer (210mm head), Jieli Technology firmware.
Bought: Amazon.ca B0D7HGZYDK. Working CUPS setup completed Nov 15 2026.

## Hardware identity

- USB: `0483:5740` (STMicroelectronics Virtual COM Port — cloned VID/PID used by
  Jieli firmware), full-speed 12Mbps, USB **printer class** proto 2 (usblp binds →
  `/dev/usb/lp0`), Serial `1234567890ABCDEF`, Product string "USB Composite Device"
- IEEE 1284 device ID (via usblp): `MFG: ;CMD:XPP,XL;MDL:M832;CLS:PRINTER;DES:LABEL PRINTER;`
- CUPS URI: `usb:///M832?serial=1234567890ABCDEF`
- Battery powered; charges ONLY from a 2A wall adapter — descriptor requests
  `bMaxPower=100mA`, a laptop port can never charge it (see debug-logs/power-watch.log)

## Hardware quirks (cost a full night to diagnose)

- **~12s-after-wake USB dropout** = battery brownout, NOT sleep. Drops even
  mid-transfer (libusb error -4 NO_DEVICE). See debug-logs/pm-watch.log:
  `power/control=on`, `runtime_status=active` the whole time — host PM exonerated.
- Keepalive/status query (6 bytes, safe, same one the vendor app polls):
  `1F 11 12 1F 11 11` → responds `1A 05 xx` (98 cover closed / 99 open) and
  `1A 06 xx` (89 paper present / 88 absent). Source: android-ref/ M832Status.java
- A systemd keepalive service (keepalive/) pings this every 5s and re-enables the
  CUPS queue when the printer reappears.

## XPP protocol framing (from driver/ src/m832d_protocol/commands.py)

- SETUP: `1f 11 08` + `1f 11 37 37` + `aa ab ac 02` + `1f 11 02 <density>` +
  `1f 11 0b` + `1f 11 35 <compression>` (density 2 default; heat fixed 0x37)
- FOOTER (job/page terminator): `1b 64 02 1b 64 02` (ESC d 2 feed, twice).
  **FIRMWARE QUIRK: the full two-feed footer must terminate EVERY page.** The
  upstream filter emitted a single `1b 64 02` between pages — this firmware
  silently discards all pages before the last one's SETUP (2-page job → only
  page 2 prints, job shows completed-successfully). Fixed in our filter.py
  (_page_output always extends FOOTER). The Android app corroborates: it frames
  each page with a status query + ESC @ reset (M832Raster.writeUncompressed).
- Raster: uncompressed GS v 0 payloads (`1d 76 30 00 ...`), 300dpi
- Density map (PPD): Default=2 Fine=1 Medium=2 Thick=4

## PPD bug found + fixed (upstream)

`driver/cups/drv/m832d.drv` shipped `MaxSize 216mm 0mm` → compiled PPD had
`MaxMediaHeight: "0"` → any app sending custom paper (Firefox always sends
Custom.WxH) produced zero-height pages → `pdftopdf filter function failed`,
`cfFilterGhostscript: Input is empty`, `raster contains no pages`.
Fix: `MinSize 25mm 25mm` / `MaxSize 216mm 2000mm` (ppd/Phomemo-M832D.ppd is the
fixed build; .orig-broken-maxsize.ppd kept for reference). Worth an upstream PR.

## Live install on this machine (nk-hub, Bazzite) — do not break

- Filter tree (root-owned, required by cupsd): `/usr/local/lib/m832d/{lib,filter,keepalive.sh}`
- PPD: installed in queue M832D (`lpadmin -P`); source copies in ppd/
- Service: `/etc/systemd/system/m832d-keepalive.service` (enabled)
- Queue: `M832D`, system default, PageSize A4 (loaded paper = ~201mm A4-width thermal
  roll, not labels; A4 printable area ≈200mm matches it). Label rolls: switch to
  w53h70 / w80h106 / w110h146. If prints come out ~half width, the PageSize is
  set to a label size while A4 paper is loaded (or vice versa).
- Filter references in PPD use absolute path `/usr/local/lib/m832d/filter/rastertom832d`
  (Bazzite /usr is immutable; *cupsFilter accepts absolute paths)

## Printing

- Firefox: pick paper "Label 110mm x 146mm" in the print dialog (Firefox lays out
  at ITS paper size — Letter gives ~51% output on 110mm stock)
- CLI: `lp -d M832D file.pdf`, options: PageSize, M832DDarkness=Thick,
  M832DThreshold=160, M832DRendering=Atkinson|FloydSteinberg|Threshold, M832DRotation

## Sources

- Driver (GPLv3, CUPS filter+PPD+BLE backend): https://github.com/rdoming2/m832d-linux → driver/
- Android print service (status semantics): https://github.com/Mohtimad/m832-android-print → android-ref/
