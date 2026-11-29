# MCT Trigger 5 Linux driver (0711:5805)

This directory contains the driver that actually matches the dongle attached to
this machine, plus the notes that explain why the vendor `ubuntu_T6_*.run`
installer cannot work with it.

See the [repository README](../README.md) for the overall layout of the repo,
how the adapter works, firmware notes and troubleshooting.

## Status: working (verified 2026-11-20)

- Host: Devuan 6 (excalibur), kernel 7.3.3, X11 + KDE, no systemd
- Device: `0711:5805`, VGA output, LG E2341 panel (1920x1080)
- Result: `cardN-VGA-1` probes, EDID/DDC read returns the mode list, modeset
  and bulk frame transfer work; the panel shows the desktop.
- Installed with DKMS as `trigger5/1.0.14`; autoloads via the USB modalias in
  `modules.alias` and the `/etc/modules` entry, so it survives reboots and
  kernel upgrades (DKMS rebuilds it).
- KDE/KScreen saved the output layout (`VGA-1-1`, 1920x1080 at +3840+1080).

Windows 11 in a VM drives the same dongle through MCT's Indirect Display Driver
(`trgidd64.inf`, section `Trigger5_install22621.NT`), which confirms the device
is Trigger 5 and healthy, but is a different rendering path from this DRM/KMS
driver.

## Local changes relative to upstream v6

`trigger5.c` carries local fixes:

1. **EDID is read once and cached, with bounded retries.** The adapter returns
   corrupt EDID replies (`checksum is invalid`) if the vendor read is issued
   while bulk frame transfers are running. `get_modes` reuses the cached EDID
   instead of re-reading it, so a re-probe (e.g. when rotating the output) can
   no longer wipe the connector's mode list. If the probe read fails, the
   driver retries from the connector poll while idle and reports the connector
   disconnected until an EDID is available, avoiding the no-EDID fallback
   stream.
2. **A full frame is pushed after a modeset, a rotation change, or (in the
   default userspace-damage mode) a framebuffer change.** Previously only
   damaged rects were sent, leaving stale rows on the panel.
3. **Damage is clipped to the visible source rect**, and the latched
   `needs_reset` flag is cleared after a successful mode re-initialisation.
4. **Native plane rotation (0/90/180/270).** The plane advertises DRM rotation;
   damage clips are mapped into panel space and sent as partial frames, with
   full frames after enable, framebuffer and rotation changes.
5. **DRM cursor plane + cursor protocol work.** A 64×64 ARGB8888 cursor
   plane is exposed and `0xC8` enable/position writes are sent (enable register
   `0xE868`). Windows evidence shows the visible cursor is a 64×64 ARGB bitmap
   uploaded in a **bulk type-2 packet**, followed by type-2 show/move/hide
   packets; `0xC8` alone is not sufficient. The Linux driver now uploads the
   64×64 bitmap and sends the type-2 show/move/hide packets as well; hardware
   verified at 1920×1080. Cursor requests are only sent while the display is
   configured, and a failed enable is latched rather than retried on every
   move.
6. **No automatic USB reset after a transfer error.** Resetting the adapter
   could take down the whole xHCI controller, so the driver now latches the
   error, stops I/O, and asks for a replug or unbind/rebind instead.
7. **Adapter default-mode table.** The `0xA4` supported-mode list is read once
   at probe and exposed read-only as `default_modes` on the card device's
   sysfs node; `trigger5-tool probe` prints it. It is informational and the
   monitor EDID remains authoritative.
8. **Optional driver-side damage.** `self_damage=1` keeps a shadow copy of the
   last sent frame and sends only changed 64×64 tiles. The framebuffer `.dirty`
   callback drops userspace clips in this mode, avoiding Xorg software-rotation
   invalid rectangles; the default path remains userspace damage.

These are local workarounds until the driver lands upstream.

## Module parameters

- `full_frame_always` (bool, default 0): send a complete frame on every update.
  Needed for X11 software rotation if you want the cursor without trailing, but
  very slow at 1080p.
- `full_frame_period_ms` (uint, default 0 = off): keep damage updates but force
  a complete frame at most once per period. `100`–`250` is a practical X11
  software-rotation setting; the cursor reappears and corruption self-heals.
- `self_damage` (bool, default 0): compare each incoming frame with a
  driver-side shadow copy and send only changed tiles. It ignores userspace
  damage clips; in this mode the framebuffer `.dirty` callback drops X's clips,
  which avoids Xorg software-rotation invalid rectangles. It costs ~8.3 MB at
  1920×1080 and scans the frame on each commit, but idle traffic drops to zero.
  The `.dirty` callback covers Xorg's `drmModeDirtyFB` path; an atomic client
  that sets `FB_DAMAGE_CLIPS` directly bypasses it.

All three are writable at runtime:
`/sys/module/trigger5/parameters/{full_frame_always,full_frame_period_ms,self_damage}`.

## Why the vendor package does not work here

The dongle enumerates as:

```
0711:5805  Magic Control Technology Corp.  MCT USB3.0 External Graphics Device
```

The `ubuntu_T6_260223.run` installer ships `T6evdi`, whose device match is
(`main.c`, `is_T6dev()`):

```c
desc.idVendor == 0x0711 && (desc.idProduct & 0xff00) == 0x5600
```

`0x5805 & 0xff00 == 0x5800`, so the daemon never claims the device. It is not
just the ID: the protocols differ. `T6evdi` expects a bulk-IN endpoint at
`0x81` and an interrupt-IN endpoint at `0x83` (`t6.h`), while this dongle has a
bulk-OUT endpoint `0x01` and an interrupt-IN endpoint `0x84`.

`0x5805` is part of MCT's **Trigger 5** USB 3.0 family. Trigger 6 (T6) is the
`0x56xx` range, which is what the vendor `.run` targets.

## What is included

`trigger5.c` is the out-of-tree DRM/KMS driver for MCT Trigger 5 adapters
(`drivers/gpu/drm/tiny/trigger5.c`). Its USB ID table explicitly includes
`0711:5805`. It only needs the bulk-OUT endpoint and control transfers, which
matches this dongle's descriptors.

Source: `[PATCH v6] drm/tiny: trigger5: Add MCT Trigger 5 USB display driver`
by Ho Jie Feng, 2026-11-12, posted for review on dri-devel. The driver is not
in the mainline kernel yet, so it is built here as a DKMS module.

The driver implements modesetting, EDID retrieval and USB framebuffer
transfers. Upstream only the HDMI path has been tested; this dongle reports the
VGA group (no USB audio interface), so the VGA path is the less-travelled one.

`tools/` contains `trigger5-tool`, a userspace helper that probes USB and
DRM/KMS details and displays a test bitmap in landscape or portrait (rotate
left/right) while exercising the hardware cursor. See
[`tools/README.md`](tools/README.md).

## Install

```sh
cd ~/Projects/MCT_USB3.0_External_Graphics_Device/linux-trigger5
sudo ./install.sh
```

The script builds the module with DKMS against the running kernel's headers and
adds `trigger5` to `/etc/modules` (Devuan's kmod init script). No systemd is
required.

A Debian package is also available; build it with `make debpkg` (or
`dpkg-buildpackage -us -uc -b`) — see the
[repository README](../README.md#building-a-debian-package) — and install
`trigger5-dkms_1.0.14_all.deb`.

For Fedora, build the `noarch` RPM with `make rpm` (requires `rpm-build`,
`dkms` and matching `kernel-devel` at install time). See
[Building a Fedora RPM package](../README.md#building-a-fedora-rpm-package).

For Arch Linux, build the DKMS package with `make archpkg` as a normal user
(requires `base-devel` and `dkms`). See
[Building an Arch Linux package](../README.md#building-an-arch-linux-package).

Manual build if you prefer:

```sh
make
sudo insmod trigger5.ko
```

## Verify

See [Testing the driver with xrandr](../README.md#testing-the-driver-with-xrandr)
in the repository README for output discovery, placement, rotation tests and
recovery commands.

```sh
dmesg | grep -i trigger5
lsmod | grep trigger5
ls /sys/class/drm/
xrandr --query            # X11
```

The dongle should appear as a new `cardN`/`cardN-VGA-1` (or `cardN-HDMI-A-1`)
and show up in the desktop's display settings as an additional monitor.

## Optional: remove the wrong (Trigger 6) driver

```sh
sudo ./remove-t6-driver.sh
```

This deletes `T6evdi`/`T6contrl` and `evdi.conf` (which currently creates two
unused evdi DRM cards at boot). The `evdi-dkms` package itself is left in
place, since other software may use it.

## Uninstall

```sh
sudo ./uninstall.sh
```

## Notes

- Kernel **6.12 or newer** is required. Compile-time guards handle the 7.x
  DRM API changes (`struct drm_atomic_state` → `drm_atomic_commit` in 7.2,
  `atomic_create_state` in 7.3). `dkms.conf` sets
  `BUILD_EXCLUSIVE_KERNEL_MIN="6.12"`, so DKMS skips older installed kernels
  instead of failing their builds.
- The module is signed neither by DKMS (no MOK key configured) nor by the
  kernel; Secure Boot is disabled on this machine, so that is fine.
- Kernel upgrades are handled by DKMS automatically.
- Installing the package while the adapter is attached replays the USB add
  event, so the module binds without a reboot. If the monitor is not ready yet,
  the driver retries the EDID at probe and during connector polling; until the
  read succeeds the connector stays disconnected and has no output. Replacing
  an already-loaded module still needs a reboot or an explicit
  `modprobe -r trigger5 && modprobe trigger5` (stop the display session first).
- **X11 runtime unplug requires a patched xorg-server** (upstream commits
  `dbcd36b` and `9babe7e7`; Ubuntu 24.04 has them in
  `21.1.12-1ubuntu1.9`). Older servers (including Debian 13 and Devuan 6 at the
  time of writing) can crash in `DGACloseScreen()` when a runtime-added GPU
  screen is removed. Wayland is not affected by this Xorg bug.
- **On GNOME Wayland, log out before unplugging/replugging.** Mutter does not
  remove GPUs; if the reattached card reuses the same `/dev/dri/cardN` path it
  logs `device already present` and can segfault `gnome-shell`. Even with a new
  card number, Mutter 46 can log GLib criticals and leave the output disabled.
  A fresh session adds the new card normally. See
  [Runtime plug and unplug](../README.md#runtime-plug-and-unplug).
- Card and connector numbers can change after a replug (`VGA-1` → `VGA-2`);
  use `card*-VGA-*`, not a hardcoded name.
- If the display appears but stays black, test it on both an HDMI and a VGA
  output if the dongle has one; upstream VGA support is untested.
- Provenance detail: the patch was retrieved from the dri-devel archive, which
  soft-wrapped a few long lines and rewrote tabs as spaces. Those lines were
  rejoined and the obfuscated `MODULE_AUTHOR` address restored. The code is
  otherwise unmodified.

## License

The driver is GPL-2.0-only (see the SPDX header in `trigger5.c`). The
packaging, scripts and documentation in this directory are also
GPL-2.0-only. See [`../LICENSE`](../LICENSE) for the full text.
