# Detailed test log (in date order)

The short overview is in [../README.md](../README.md). All numbers are from a small number of runs on one pair of machines.

## Contents

- [Results (one unplug/replug per trial)](#results-one-unplugreplug-per-trial)
- [What the log shows](#what-the-log-shows)
- [Things that did not recover a dead port](#things-that-did-not-recover-a-dead-port)
- [Runtime PM check (2026-12-16)](#runtime-pm-check-2026-12-16)
- [Boot with nothing connected: the first plug failed (2026-12-16)](#boot-with-nothing-connected-the-first-plug-failed-2026-12-16)
- [Same-machine loop and another cable (2026-12-16)](#same-machine-loop-and-another-cable-2026-12-16)
- [With a 1000 ms delay, the first plug works (2026-12-17)](#with-a-1000-ms-delay-the-first-plug-works-2026-12-17)
- [Without the retimer scan, the link still drops once but comes back (2026-12-17)](#without-the-retimer-scan-the-link-still-drops-once-but-comes-back-2026-12-17)
- [Maintainer's retimer.c bail-out patch, same-machine loop, stock vs patched (2026-12-18)](#maintainers-retimerc-bail-out-patch-same-machine-loop-stock-vs-patched-2026-12-18)
- [Reviving a dead port with a lane-disable toggle (2026-12-19)](#reviving-a-dead-port-with-a-lane-disable-toggle-2026-12-19)
- [Two machines, two cables crossed, rear ports only (2026-12-21)](#two-machines-two-cables-crossed-rear-ports-only-2026-12-21)
- [Two cables crossed: pulling one of them (2026-12-21)](#two-cables-crossed-pulling-one-of-them-2026-12-21)
- [Mainline v7.4 (2026-12-21)](#mainline-v74-2026-12-21)
- [A USB4 device instead of a host (2026-12-21)](#a-usb4-device-instead-of-a-host-2026-12-21)
- [Two crossed cables with the 1000 ms delay (2026-12-21)](#two-crossed-cables-with-the-1000-ms-delay-2026-12-21)
- [The USB4 device again, no PCIe tunnel (2026-12-22)](#the-usb4-device-again-no-pcie-tunnel-2026-12-22)
- [Two hosts on a Gen 3 link (2026-12-22)](#two-hosts-on-a-gen-3-link-2026-12-22)
- [Gen 3 link with the retimer scan skipped (2026-12-23)](#gen-3-link-with-the-retimer-scan-skipped-2026-12-23)
- [LD toggle on a healthy Gen 4 link (2026-12-23)](#ld-toggle-on-a-healthy-gen-4-link-2026-12-23)

## Results (one unplug/replug per trial)

| Port | Delay before retimer scan | Trials | Port stayed dead | Cable out for (approx.) |
|---|---|---|---|---|
| JHL9580 (rear) | none | 6 | **6** | 6-45 s |
| JHL9580 (rear) | 300 ms | 10 | 0 | about 5 s |
| JHL9580 (rear) | 1000 ms | 30 | 0 | 9-37 s |
| JHL9580 (rear) | 1000 ms, 2026-12-17 | 6 | 0 | not recorded |
| JHL9580 (rear) | no delay, retimer scan skipped, 2026-12-17 | 6 | 0 | about 7-8 s |
| AMD USB4 (front) | none | 8 | 0 | about 5 s |
| JHL9580 (rear) | none, stock driver, `pcie_aspm.policy=performance` | 3 | **3** | about 7.5-8.7 s |
| JHL9580 (rear) | none, stock driver, freshly reinstalled Ubuntu on one box (ASPM `default`) | 1 | **1** | about 6 s |

One of the "none" trials used a 6 s unplug, the same timing as the 300 ms and front rows, and the port stayed dead.

The two `pcie_aspm` / reinstalled rows were run on 2026-12-01. `pcie_aspm.policy=performance` (confirmed in `/sys/module/pcie_aspm/parameters/policy`) did not change the result. In each of those trials the unplug notification came about 0.14-0.17 s after the plug notification, as in the log below. Keeping the host router, the NHI and the bridges above it out of runtime suspend did not help either (6 of 6 stayed dead, see [Runtime PM check](#runtime-pm-check-2026-12-16)).

First plug after booting with nothing connected (one run each):

| Cable | Retimer scan | Result |
|---|---|---|
| unit1 to unit2, 80 Gb/s | stock driver | failed |
| unit1 to unit2, 40 Gb/s | stock driver | failed |
| unit1 to itself, 80 Gb/s | stock driver | failed |
| unit1 to unit2, 80 Gb/s | 1000 ms delay | worked |
| unit1 to unit2, 80 Gb/s | no delay, skipped | worked |

- "none": 2 trials with the unmodified distro driver, 4 with modified builds whose discovery path was unchanged (two of them the same module with the delay set to 0).
- The 300 ms trials all used the same cable/port.
- Small numbers, one pair of machines. Not tested on other boards or on a mainline kernel.

## What the log shows

Without the delay ([logs/stock-driver-port-stays-down.txt](../logs/stock-driver-port-stays-down.txt)): an unplug event arrives about 150 ms after the plug, while the retimer scan is using the sideband, and no further plug event ever comes.

With the delay ([logs/delay-1000ms-link-comes-back.txt](../logs/delay-1000ms-link-comes-back.txt)): the same unplug arrives, then a plug event follows, and the host is found a few seconds later.

With the retimer scan skipped ([logs/skip-retimer-20261217/](../logs/skip-retimer-20261217/)): the same drop still happens, 40-128 ms after the plug, and the link comes back 164-169 ms later. So the drop itself does not depend on the scan.

## Things that did not recover a dead port

Replugging, NHI unbind/bind, downstream port reset (`PORT_CS_19.DPR`), router offline/online over the sideband (timed out). Only a reboot did. (Later, a lane-disable toggle revived some dead ports, see [below](#reviving-a-dead-port-with-a-lane-disable-toggle-2026-12-19).)

## Runtime PM check (2026-12-16)

Question: does the port come back if the Thunderbolt host is kept out of runtime suspend?

Setup: same two machines, stock distro driver (`7.3.0-1004-oem`), no extra kernel parameters. After each boot we wrote `on` to `/sys/bus/thunderbolt/devices/0-0/power/control` (host router) and `/sys/bus/pci/devices/0000:67:00.0/power/control` (NHI), and logged their `runtime_status` every 0.5 s. One rear cable was unplugged at one end, left out for about 6-10 s (by hand), and plugged back in. Both machines were rebooted between trials.

| Trial | Port came back | Host router / NHI during the trial |
|---|---|---|
| 1 | no | `on` / `active` throughout |
| 2 | no | `on` / `active` throughout |
| 3 | no | `on` / `active` throughout |

In every trial `usb4_portN/link` stayed `none` on both ends, no new hotplug event arrived after the replug (the only message is `host disconnected`), and it stayed that way for minutes. So in these runs the host router and the NHI were not runtime-suspended, and keeping them awake did not help. Three trials on one pair of machines.

Not tested: `power/control` on the individual `usb4_portN` devices or on the upstream PCIe bridges. Dynamic debug could not be enabled in this run (`Operation not permitted`), so the kernel log is less detailed than in the first run.

Logs: [logs/runtime-pm-20261216/](../logs/runtime-pm-20261216/) — `trial?-state-unitN.txt` (link state and runtime status, one line per change) and `trial?-kern-unitN.txt` (kernel messages). `unit1` timestamps are JST, `unit2` timestamps are UTC. In trial 1 the cable was replugged several more times after the port had stuck; only the first replug counts as a trial.

### Second round: the bridges above the NHI too (2026-12-16)

`usb4_portN` devices have no `power/control` at all (their `power/` directory only has `wakeup` attributes), so there is nothing to set there. Instead we also wrote `on` to the PCIe devices above the NHI: `66:00.0`, `66:01.0`-`66:03.0`, `65:00.0` (JHL9580 bridges) and `00:03.2` (the AMD root port), in addition to the host router and the NHI, and logged all of their `runtime_status` every 0.5 s. Same procedure as above (3 trials, reboot between trials).

| Trial | Port came back | Host router, NHI, bridges, root port during the trial |
|---|---|---|
| 1 | no | `on` / `active` throughout |
| 2 | no | `on` / `active` throughout |
| 3 | no | `on` / `active` throughout |

Same result: `link` stayed `none` on both ends, no new hotplug event, only `host disconnected` in the kernel log. In total 6 of 6 trials with runtime suspend blocked did not come back. Still a small number on one pair of machines.

Logs: [logs/runtime-pm-bridges-20261216/](../logs/runtime-pm-bridges-20261216/) (same file layout as above; the state lines also show the bridges and the root port).

## Boot with nothing connected: the first plug failed (2026-12-16)

Both machines were booted with no cable between them, stock distro driver (`7.3.0-1004-oem`), `thunderbolt.dyndbg=+p`. One rear cable was then plugged in. The link did not come up at all (`usb4_port1/link` stayed `none` on both machines), so this run never reached the replug. Unplugging and plugging back in afterwards produced no hotplug event on `0:1`.

```
20:14:28.135641 acking hot plug event on 0:1
20:14:28.136468 0:1: hotplug: scanning
20:14:28.136611 0:1: is connected, link is up (state: 2)
20:14:28.167290 0:1: reading NVM authentication status of retimers
20:14:28.252678 acking hot unplug event on 0:1
20:14:28.739571 0:1: disabling sideband transactions
20:14:29.240834 0:1: hotplug: no switch found
20:14:29.241166 0:1: xdomain unplugged
```

One run only. Full kernel logs of both machines: [logs/first-plug-20261216/](../logs/first-plug-20261216/) (kernel messages only; MAC addresses, serial numbers and UUIDs redacted; `unit1` timestamps are JST, `unit2` timestamps are UTC).

## Same-machine loop and another cable (2026-12-16)

Two more cold-plug tests, each booted with nothing on the rear ports, stock distro driver, `thunderbolt.dyndbg=+p`. In both the link dropped shortly after the plug and no XDomain appeared. One run each.

| Test | Cable | Hot unplug after hot plug |
|---|---|---|
| unit1 rear port to unit1 rear port | 80 Gb/s Thunderbolt 5 | about 147 ms, both ports (`0:1` and `0:3`) |
| unit1 to unit2, rear to rear | 40 Gb/s USB4 (UGREEN) | about 133 ms (unit1), 135 ms (unit2) |

In the loop test `0:3` dropped too, although the driver had not started handling it yet (its `hotplug: scanning` only comes later).

NVM version reads 61.83 on both machines. System BIOS is 1.09 on unit1 and 1.12 on unit2.

Full kernel logs: [logs/cable-tests-20261216/](../logs/cable-tests-20261216/) (MAC addresses, serial numbers, UUIDs, IP addresses and user/host names redacted or replaced; `unit1` timestamps are JST, `unit2` timestamps are UTC).

## With a 1000 ms delay, the first plug works (2026-12-17)

Same cold-plug flow as above (both machines booted with no cable, then one 80 Gb/s cable, rear to rear), with the [test patch](../xdomain-retimer-delay.diff) and `thunderbolt.xdomain_retimer_delay_ms=1000` on both machines.

The first plug worked: 80 Gb/s, XDomain found. unit1 (unit2 shows the same sequence):

```
00:07:12.376543 hot plug event on 0:1
00:07:12.377671 host scan: delay 1000 ms
00:07:12.939435 hot unplug event on 0:1     <- during the delay
00:07:13.103418 hot plug event on 0:1
00:07:13.430402 reading NVM authentication status of retimers
00:07:13.734449 hotplug: no switch found
00:07:13.735169 host scan: delay 1000 ms
00:07:14.773401 reading NVM authentication status of retimers
00:07:16.310595 0-1: new host found
```

The link drops once about 560 ms after the plug, before the driver has started the retimer scan, and comes back about 160 ms later. With the stock driver the unplug came 85-150 ms after `reading NVM authentication status of retimers` and the link never came back. Our reading is that the sideband access collides with the link while it is still settling; this is not proven.

Replugging afterwards recovered every time (6 disconnects, 6 times `new host found`).

One boot only. Full kernel logs: [logs/delay-first-plug-20261217/](../logs/delay-first-plug-20261217/) (same redaction as above; `unit1` timestamps are JST, `unit2` timestamps are UTC).

## Without the retimer scan, the link still drops once but comes back (2026-12-17)

Same cold-plug flow, with the [test patch](../xdomain-retimer-delay.diff), `thunderbolt.xdomain_retimer_delay_ms=0` and `thunderbolt.xdomain_skip_retimer=Y` on both machines (no delay, `tb_retimer_scan()` not called in the XDomain path).

The first plug and then 6 replugs all ended with `new host found` on both machines (no failures). unit1, first plug:

```
22:26:17.736481 hot plug event on 0:1
22:26:17.737401 host scan: delay 0 ms, skip retimer 1
22:26:17.849549 hot unplug event on 0:1
22:26:18.014509 hot plug event on 0:1
22:26:19.282140 0-1: new host found
```

In all 7 plugs the link dropped once, 40-128 ms after the hot plug, and came back 164-169 ms later. One boot only. Full kernel logs: [logs/skip-retimer-20261217/](../logs/skip-retimer-20261217/) (same redaction as above; `unit1` timestamps are JST, `unit2` timestamps are UTC).

## Maintainer's retimer.c bail-out patch, same-machine loop, stock vs patched (2026-12-18)

Mika Westerberg suggested a test patch that makes `tb_retimer_scan()` return as soon as a retimer sideband transaction times out (`-ETIMEDOUT`) instead of going on. Applied to Ubuntu `linux-oem-7.3 7.3.0-1004.4` as [mika-retimer-timeout-bailout.diff](../mika-retimer-timeout-bailout.diff) (one change from the original: `tb_retimer_nvm_authenticate_status()` has no `status_len` argument in this tree, so the same logic is applied without it).

Setup: unit1 only, rear port `0:1` to rear port `0:3` with one 80 Gb/s cable, booted with nothing connected, `thunderbolt.dyndbg=+p`, `tbtrace` enabled, one plug, then unplug one end and plug it again. Same procedure for both drivers, one run each:

| | First plug after boot | Replug (cable out for) |
|---|---|---|
| Patched | came up (both ports Gen 4, x2, CL0) | failed (6.6 s) |
| Stock | came up | failed (9.3 s) |

Replug, patched (ms after the hot plug event): unplug event at 92 (`0:1`) and 95 (`0:3`); `0:1` `no switch found` at about 500; `0:3` `link is not up (state: 1), retrying...` 7 times, then `is unplugged (state: 7)` at about 1230. Both ports stay at `link=none`, adapter state 1.

Replug, stock: unplug event at 107; `disabling sideband transactions` at about 604; `no switch found` at about 1100; `0:3` retries twice, then `is unplugged (state: 7)`. Both ports stay at `link=none`, adapter state 1.

Registers read after the failure (`tbdump -r 0 -a N -N 1 -vv`), about 40 s later and again about a minute later with the same values:

| | `PORT_CS_1` adapter 1 | `PORT_CS_1` adapter 3 | `LANE_ADP_CS_1` |
|---|---|---|---|
| Patched | `0x80120408` (Pending=1, retimer index 1) | `0x03220008` (Pending=0, No Response=1) | adapter state 1 (Training), Gen 4, x2 |
| Stock | `0x81220408` (Pending=1, retimer index 2) | `0x03220008` | adapter state 1 (Training), Gen 4, x2 |

What this shows, and what it does not: the patch makes the scan give up earlier (about 500 ms instead of about 1.1 s) but the port does not come back in either case, and the Pending bit on adapter 1 stays set. The unplug about 100 ms after the plug also happens with no second host. The first plug did not drop in these two runs, unlike the 2026-12-16 loop test above (147 ms), so the first-plug behaviour of the loop is not consistent between boots and we do not know why. One run each; this is not statistics.

The trace of the first plug lost its first ~20 ms (the buffer was drained by mistake while dumping), so only the replug traces are included. Full kernel logs and traces: [logs/mika-patch-20261218/](../logs/mika-patch-20261218/) (MAC addresses, serial numbers, UUIDs, router UIDs and host names redacted, UFW lines removed; times are seconds since boot).

## Reviving a dead port with a lane-disable toggle (2026-12-19)

Mika Westerberg suggested toggling `LANE_ADP_CS_1.LD` on the dead port (`LD=1`, wait 1 s, `LD=0`). `tbset` could not be used here: the distro kernel has `CONFIG_USB4_DEBUGFS_WRITE` off, and when it is enabled Secure Boot lockdown makes the writable debugfs files unopenable, even for reading (`tbdump` then fails with `Operation not permitted`). So the same read-modify-write of `LANE_ADP_CS_1` is done from a root-only sysfs file `usb4_portN/lane_disable` added to the module: [lane-disable-sysfs.diff](../lane-disable-sysfs.diff) (GPL-2.0, against `linux-oem-7.3 7.3.0-1004.4`, `usb4_port.c`; no other change). `ldtrial.sh` is the small script used to record the state and run the toggle.

Setup: unit1 only, rear port `0:1` to rear port `0:3` with one 80 Gb/s cable, stock driver plus that sysfs file, `thunderbolt.dyndbg=+p`. Each trial: reboot with nothing connected, plug in; if the link came up, unplug one end and plug it again after 6-9 s. If the port was dead, toggle `LD` on adapter 1.

| Dead port after | Trials | Revived by the toggle |
|---|---|---|
| the first plug after boot | 3 | **3** |
| a replug (the link had been up) | 8 | **1** |

- In 5 of the 8 boots the first plug came up (no toggle needed there).
- When it revived (about 0.17 s after `LD=0`): `hotplug: scanning`, `link is up (state: 2)`, the retimer read (`disabling sideband transactions`, `no switch found` as in every run), and about 1.9 s after the `LD=0` write `new host found` on both `0-1` and `0-3`. No reboot.
- In the 8 replug cases `PORT_CS_1` on adapter 1 was `0x00000000` in two (neither revived) and `0x81220408` (Pending=1) in six. The one that revived (boot 7) had Pending=1; afterwards `PORT_CS_1` read `0x03220008`. On the first replug case we also tried a second identical toggle, a toggle on adapter 3, and both adapters with `LD=1` for 3 s: no effect.
- Small numbers, one machine. We do not know why the two kinds of dead port differ.

Kernel logs (full boot logs; MAC addresses, serial numbers, UUIDs, router UIDs and host names redacted, UFW lines removed; times are seconds since boot): [logs/ld-20261219/](../logs/ld-20261219/). `boot1` is the first boot of the series (first plug dead, revived, then a replug that stayed dead, then the variants); `boot2` to `boot8` are one boot each.

## Two machines, two cables crossed, rear ports only (2026-12-21)

Both machines have the JHL9580. Rear upper port of unit1 to rear lower port of unit2, and rear lower of unit1 to rear upper of unit2 (two 80 Gb/s cables), stock driver, `thunderbolt.dyndbg=+p`.

- Reboot with **nothing connected**, then plug both cables: **both first plugs failed** (one boot, two cables) (the link came up, an unplug event arrived about 0.1 s later during the retimer read, then `link=none`). Toggling `LD` on the unit1 side (the only side with the sysfs file) revived neither port.
- Reboot with **both cables already plugged**: **both links were up from boot** (one boot, two links) (`new host found`, 40 Gb/s x 2 lanes each). One of them dropped and was re-detected about 6 s into boot on unit1 (see the log).
- With both links up, `thunderbolt_net`, TCP: one link 16-29 Gbit/s (varies by run), both links at the same time 22.5 + 23.2 = 45.7 Gbit/s. 20 KB round trip about 50 µs per link.

One boot per condition, same pair of machines. We do not know why "plugged at boot" works. Boot logs (thunderbolt lines only; MAC addresses, UUIDs, uids redacted): [logs/rear-cross-20261221/](../logs/rear-cross-20261221/).

## Two cables crossed: pulling one of them (2026-12-21)

Same setup as the section above, both links up. The cable on the rear upper port (`0:1`) of unit1 was pulled and plugged into the same port again about 17 s later. Stock driver, one run.

- **The replugged link stayed dead** on both machines (unplug event about 0.17 s after the plug, then `link=none`).
- **The other link, which nobody touched, also dropped** twice, about 1.2 s before the pulled port reported the unplug, and came back by itself (`new host found` about 2 s later). We do not know why; the pull may have disturbed it mechanically.
- The network interface of that link was re-created, so its IP address was lost until it was set again.
- Rebooting both machines with both cables left in brought both links up again.

Logs: [../logs/rear-cross-20261221/](../logs/rear-cross-20261221/) (`*-replug-one-cable.txt`).

### Three more boots with both cables left in (2026-12-21)

Both machines were rebooted three more times with the cables untouched. All three boots ended with both links up and `new host found` twice on both machines, so 5 of 5 boots in total. On unit1 only, both links dropped once (`xdomain unplugged`) during each of these boots before coming up; unit2 showed no drop. We do not know why. Logs: `*-boot-cables-plugged-repeat1.txt` to `repeat3.txt` in the same directory.

## Mainline v7.4 (2026-12-21)

Both machines booted the kernel.ubuntu.com mainline build `7.4.0-070400-generic`, signed with our own key (Secure Boot enabled, `/sys/kernel/security/lockdown` reads `none`). Same two crossed 80 Gb/s cables, `thunderbolt.dyndbg=+p`. `CONFIG_USB4_DEBUGFS_WRITE` is not set in this build, so we could read the registers but not write them.

| Case | Result (one run each) |
|---|---|
| Booted with both cables plugged | both links up |
| Then one cable pulled and plugged again | that link stayed dead; the other link stayed up |
| Booted with nothing connected, then both cables plugged | both links failed |

In the failing cases an unplug event arrived 121-164 ms after the plug, during the retimer read, followed by `no switch found` and `link=none`. `PORT_CS_1` of the failed adapters read `0x81220408` (Pending set) on both ends after the replug, and on unit1 after the first plug; unit2 read `0x03220408` (Pending clear) after the first plug.

Logs: [logs/mainline-v7.4-20261221/](../logs/mainline-v7.4-20261221/) (thunderbolt lines and port registers).

## A USB4 device instead of a host (2026-12-21)

unit1, mainline `7.4.0-070400-generic`, booted with nothing connected. A UGREEN USB4 SSD enclosure (ASMedia, `174c:2463`) with its own cable on rear port `0:1`. The link to the enclosure is 20 Gb/s x 2 lanes (the failing host-to-host case also happens with a 40 Gb/s cable, see the first-plug table).

| Plug | Unplug during the retimer read | Retimer reads | What followed (security level `user`) |
|---|---|---|---|
| First plug after boot, device not authorized | none | completed, about 0.2 s each | `0:1` unplug 10 s after the plug, then the enclosure came back as a USB 2.0 device |
| Replug, device authorized as soon as it appeared | none | completed, about 0.2 s each | stayed USB4; the SSD showed up as an NVMe drive |

One run each. In the authorized run the NVMe drive appeared about 19 s after the plug: the host router went into runtime suspend, and on resume the driver logged `0:1: is unplugged (state: 7), retrying...`, followed by new plug events; the link was back within about 0.1 s. The adapter `0:2` (second lane) unplug events are the normal lane bonding messages.

Logs and `tbtrace` dumps: [logs/usb4-device-20261221/](../logs/usb4-device-20261221/) (kernel lines for Thunderbolt/USB/NVMe only; device UUID, UID and serial number redacted).

## Two crossed cables with the 1000 ms delay (2026-12-21)

Same two machines and cables. `7.3.0-1004-oem` with the [test patch](../xdomain-retimer-delay.diff) and `thunderbolt.xdomain_retimer_delay_ms=1000` on both.

| Case | Result (one boot) |
|---|---|
| Booted with nothing connected, then both cables plugged | both links up, 40 Gb/s x 2 lanes each |
| Then replug at the unit1 end: upper, lower, upper, lower | 4 of 4 came back |

The drop still happens: on each first plug an unplug event arrived 83-123 ms after the plug, followed by a new plug event about 160 ms later. The scan had not read the retimers yet. The host was found about 4 s after the first plug. In the replugs, `new host found` came 10-13 s after `host disconnected` (this includes the time the cable was out), and the link on the other port did not drop.

Logs: [logs/delay-cross-20261221/](../logs/delay-cross-20261221/) (thunderbolt lines of both machines, whole boot).

## The USB4 device again, no PCIe tunnel (2026-12-22)

Question: was the unplug 10 s after the plug in the [first device test](#a-usb4-device-instead-of-a-host-2026-12-21) done by hand? No. We repeated it: unit1, mainline v7.4, booted with nothing connected, same enclosure on rear port `0:1`, not authorized (no PCIe tunnel), nobody touching it after the plug.

| Run | Plug event on `0:1` | Unplug event on `0:1` | Difference |
|---|---|---|---|
| 2026-12-21 | 187.988 | 198.015 | 10.027 s |
| 2026-12-22 | 245.217 | 255.243 | 10.027 s |

- In the second run the trace shows no control traffic at all for the 9.4 s before the unplug event. About 2 s after the unplug the enclosure comes back as a USB 2.0 device.
- In earlier tests (November, kernel 7.0) the same enclosure also disconnected after 10 s on the front ports (AMD USB4) of these boxes and on another AMD machine.
- With the PCIe tunnel (authorized) it stayed connected (one run).

So this looks like the behaviour of the enclosure (it gives up USB4 when no tunnel is set up), not of the JHL9580. We have no second USB4 device to compare.

Logs and trace: [logs/usb4-device-20261222/](../logs/usb4-device-20261222/) (UUID, UID and serial number redacted).

## Two hosts on a Gen 3 link (2026-12-22)

Question: the two hosts are USB4 v2 and link at Gen 4, the enclosure is v1 and links at Gen 3. Is the early unplug specific to Gen 4? We connected the two machines with the enclosure's 40 Gb/s cable (one cable, unit1 `0:1` to unit2 `0:3`). `7.3.0-1004-oem` with the [test patch](../xdomain-retimer-delay.diff), 1000 ms delay.

| Case (one run each) | Result |
|---|---|
| Plugged after boot | unplug event 69-71 ms after the plug, no new plug event, `link=none` |
| Both machines rebooted with the cable in | link up, 20.0 Gb/s x 2 lanes (Gen 3) on both |
| Then replug | unplug event 85-88 ms after the plug, no new plug event, `link=none` |

- After the first failure `LANE_ADP_CS_1` read `0x5c14001e` on the failed port of both machines (current speed field = Gen 3, adapter state 7).
- So the drop is not specific to Gen 4. The difference is what follows: with the 80 Gb/s cables a new plug event came about 160 ms later, here it did not, although the driver was still waiting and had not started the retimer scan. The delay therefore does not help with this cable.
- `PORT_CS_1` read `0x00000000` here (Pending not set).

The stock driver failed with a 40 Gb/s cable too ([2026-12-16](../logs/cable-tests-20261216/)). Logs: [logs/gen3-hosts-20261222/](../logs/gen3-hosts-20261222/).

## Gen 3 link with the retimer scan skipped (2026-12-23)

Question: the maintainer pointed out that Windows does not access the sideband at the moment, so the same unplug could happen there without being noticed. What happens on Linux when the driver does not read the retimers at all? `7.3.0-1004-oem` with the [test patch](../xdomain-retimer-delay.diff), `xdomain_retimer_delay_ms=0`, `xdomain_skip_retimer=Y` on both machines, switched at runtime (no reboot in the whole sequence).

| Step | Result |
|---|---|
| Both 80 Gb/s cables pulled, one 40 Gb/s cable plugged (unit1 `0:1` to unit2 `0:3`) | unplug event 48-50 ms after the plug, no new plug event, `link=none` |
| 40 Gb/s cable pulled, both 80 Gb/s cables plugged | both links up, 40 Gb/s x 2 lanes each |

- With the 80 Gb/s cables the early unplug still came (96-144 ms after the plug), a new plug event followed 162-166 ms later, and the host was found about 1.5 s after the plug.
- With the 40 Gb/s cable the link did not come back although the driver did not start a retimer scan. So on this Gen 3 link the retimer scan is not what keeps the link down.
- The ports that failed with the 40 Gb/s cable worked again with the 80 Gb/s cables without a reboot. `PORT_CS_1` read `0x00000000` in the failed state.

One run. Logs: [logs/skip-gen3-20261223/](../logs/skip-gen3-20261223/).

## LD toggle on a healthy Gen 4 link (2026-12-23)

Question from the maintainer: is it the same if the `LD` bit is toggled with the Gen 4 link? So: does the early unplug also come when the link is retrained without touching the cable?

Two machines, two crossed 80 Gb/s cables, both links up at 40 Gb/s x 2. On unit1 port `0:1`: `LANE_ADP_CS_1.LD=1`, 1 s, `LD=0`, repeated about every 6 s. `7.3.0-1004-oem` with the [delay/skip patch](../xdomain-retimer-delay.diff) and the [LD sysfs file](../lane-disable-sysfs.diff) on unit1. Nobody touched the cables.

| Retimer scan | Toggles | Early unplug (either machine) | Link came back | `new host found` after `LD=0` |
|---|---|---|---|---|
| skipped (`xdomain_skip_retimer=Y`) | 14 | 0 | 14 | about 1.4 s |
| normal, no delay (as in the stock driver) | 10 | 0 | 10 | about 1.7 s |

- With the normal scan the retimer reads completed on both machines all 10 times and nothing got stuck.
- In 2 of the 24 toggles the `LD=0` write did not stick: the write returned 0, but `LANE_ADP_CS_1` still read `0x1c14401e` (LD set) and there was no plug event. Writing `LD=0` once more brought the link up.

For comparison, the [2026-12-19 loopback logs](../logs/ld-20261219/) (one machine, 80 Gb/s cable, stock scan), counted again:

| How the link was started | Count | Early unplug | Result |
|---|---|---|---|
| Cable plugged by hand | 16 | 11 (65-262 ms after the plug) | all 11 dead |
| Cable plugged by hand | | 5 without | all 5 up |
| `LD` toggle that produced a plug event | 4 | 0 | all 4 up |

So in these runs the early unplug came only after a physical plug, and the sideband got stuck only when that unplug came. This fits a cause outside the link training itself, such as the PD, but does not prove it.

Logs: [logs/ld-gen4-20261223/](../logs/ld-gen4-20261223/) (thunderbolt lines; UUIDs and uids redacted).
