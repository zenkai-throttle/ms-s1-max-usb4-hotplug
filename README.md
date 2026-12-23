# USB4 v2 host-to-host: the port that does not come back after replug

Two **MINISFORUM MS-S1 MAX (AMD Ryzen AI Max+ 395)** boxes, connected through their rear **Intel JHL9580** USB4 v2 ports on Linux. After a cable is plugged in, the port often stays dead until reboot.

| Where to go | What is there |
|---|---|
| this page | the findings in one screen |
| [REPRODUCE.md](REPRODUCE.md) | how to try it yourself |
| [docs/LOG.md](docs/LOG.md) | every test, in date order, with tables |
| [logs/](logs/) | kernel logs and traces |

This is a measurement log by one person with an AI coding assistant (Claude Code). A human operated the machines and did the replugging. We do **not** claim to know the root cause.

## Status of the suggested tests (2026-12-23)

| Suggested | Status | Outcome |
|---|---|---|
| `retimer.c` bail-out patch (same-machine loop) | done 2026-12-18 | the scan gives up earlier, but the replugged port stays dead. [Details](docs/LOG.md#maintainers-retimerc-bail-out-patch-same-machine-loop-stock-vs-patched-2026-12-18) |
| `LANE_ADP_CS_1.LD` toggle | done 2026-12-19 | revives a port dead after the first plug (3 of 3), rarely one dead after a replug (1 of 8). [Details](docs/LOG.md#reviving-a-dead-port-with-a-lane-disable-toggle-2026-12-19) |
| `LD` toggle on a healthy Gen 4 link between two hosts | done 2026-12-23 | **24 of 24 came back, no early unplug, no stuck sideband**, also with the normal retimer scan. The early unplug only shows up after a physical plug. [Details](docs/LOG.md#ld-toggle-on-a-healthy-gen-4-link-2026-12-23) |
| Mainline kernel | done 2026-12-21 (v7.4) | the replug and the first plug after boot fail the same way. [Details](docs/LOG.md#mainline-v74-2026-12-21) |
| A USB4 device instead of the other host | done 2026-12-21 | no unplug during the retimer read. [Details](docs/LOG.md#a-usb4-device-instead-of-a-host-2026-12-21) |
| Same device, no PCIe tunnel, hands off | done 2026-12-22 | reproduced: unplug 10.027 s after the plug, both times. It looks like the enclosure itself. [Details](docs/LOG.md#the-usb4-device-again-no-pcie-tunnel-2026-12-22) |
| Gen 4 vs Gen 3 link (hosts are v2, the device is v1) | done 2026-12-22 | two hosts on a Gen 3 link drop as well. [Details](docs/LOG.md#two-hosts-on-a-gen-3-link-2026-12-22) |
| Retimer / PD firmware (BIOS) | asked the vendor 2026-12-19 | no answer yet. The maintainer sees no reasonable software fix and suspects the PD firmware (2026-12-22) |

New since then: two machines with two crossed cables ([details](docs/LOG.md#two-machines-two-cables-crossed-rear-ports-only-2026-12-21)). **Both links come up when the cables are already in at boot (5 of 5 boots)**; plugged in after boot, both failed with the stock driver (one boot). With a 1000 ms delay before the retimer scan, both came up when plugged after boot, and 4 of 4 replugs recovered ([details](docs/LOG.md#two-crossed-cables-with-the-1000-ms-delay-2026-12-21)).

## Setup

| Item | Value |
|---|---|
| Boxes | 2 x MS-S1 MAX, BIOS 1.09 and 1.12, both on defaults |
| Rear ports | JHL9580 `8086:5781` (rev 84), NVM 61.83; no retimer devices show up in sysfs for these ports |
| OS / kernel | Ubuntu 26.04.1 / `7.3.0-1004-oem` |
| Cables | 2 x 80 Gb/s Thunderbolt 5, rear to rear, `thunderbolt_net` |

## Findings

1. **What fails.** Shortly after a plug (about 90-150 ms) an unplug event arrives although nobody pulled the cable. With the stock driver it lands while the retimer scan is using the sideband, and the port stays at `link=none`, adapter state 1.
2. **The drop itself is not caused by the scan.** With the scan skipped the link still drops once, then comes back 164-169 ms later.
3. **With 80 Gb/s cables, delaying or skipping the scan avoided the dead port** in every run tried that way (diagnostic patch, not a fix). With a 40 Gb/s cable (Gen 3 link) neither helped: no link after a plug (delay 2 of 2, skip 1 of 1). After the skip run the same ports worked again with the 80 Gb/s cables, without a reboot.
4. **The early unplug was only seen after a physical plug.** Retraining the same Gen 4 link in software (`LD` toggle, cable untouched) never showed it (28 of 28), and the retimer scan then completed normally.
5. **It does not need a second host.** It also happens with one box, rear port to rear port.
6. **Cables already plugged at boot come up.** In the two-cable setup: both links up in 5 of 5 boots.

## Results

"Dead" = the port stayed at `link=none`.

### Fails

| Situation (stock driver unless noted) | Runs | Result |
|---|---|---|
| Replug between two machines | 6 | 6 dead |
| Same, `pcie_aspm.policy=performance` / freshly reinstalled box | 3 / 1 | all dead |
| Replug with runtime PM blocked | 6 | 6 dead |
| First plug after boot, two machines, one cable | 2 | 2 dead |
| First plug after boot, two machines, two crossed cables | 1 boot | both cables dead |
| Two crossed cables up, then replug one | 1 | dead (the untouched link dropped briefly and recovered) |
| Two machines, 40 Gb/s cable (Gen 3), **with** the 1000 ms delay: plug after boot / replug | 1 / 1 | both dead |
| Two machines, 40 Gb/s cable (Gen 3), retimer scan **skipped**: plug | 1 | no link, but the ports recovered without a reboot ([details](docs/LOG.md#gen-3-link-with-the-retimer-scan-skipped-2026-12-23)) |
| Loopback (one box), first plug after boot | 10 boots | 4 dead, 6 up |
| Loopback, replug after the link had been up | 9 | 9 dead |
| Loopback with the maintainer's `retimer.c` bail-out patch | first plug 1 / replug 1 | up / dead |

### Works

| Situation | Runs | Result |
|---|---|---|
| Two crossed cables, plugged **before** boot | 5 boots | both links up |
| One 40 Gb/s cable (Gen 3), plugged **before** boot, 1000 ms delay | 1 boot | link up, 20 Gb/s x 2 |
| Two crossed cables, 1000 ms delay: plugged after boot | 1 boot | both links up |
| Same, then replug (upper and lower, twice each) | 4 | all came back |
| 300 ms / 1000 ms delay before the retimer scan, 80 Gb/s cables | 10 / 36 | no dead port |
| Retimer scan skipped, 80 Gb/s cables | 9 | no dead port |
| Front USB4 (AMD) ports | 8 | no dead port |

### Recovering a dead port

| Method | Result |
|---|---|
| Reboot | recovered every time it was tried |
| `LANE_ADP_CS_1.LD` = 1, 1 s, 0 (port dead after the first plug) | 3 of 3 revived |
| Same (port dead after a replug) | 1 of 8 revived |
| Replug, NHI unbind/bind, `PORT_CS_19.DPR`, router offline/online | did not recover |

With two links up, `thunderbolt_net` gave 45.7 Gbit/s over both at once (16-29 Gbit/s on one, TCP).

## Test patch

[xdomain-retimer-delay.diff](xdomain-retimer-delay.diff) (GPL-2.0, against Ubuntu `linux-oem-7.3 7.3.0-1004.4`, `drivers/thunderbolt/tb.c`) adds two module parameters:

- `thunderbolt.xdomain_retimer_delay_ms` — wait before reading retimers when the other end is another host (0 = original behaviour)
- `thunderbolt.xdomain_skip_retimer` — do not read them at all

It sleeps while holding `tb->lock`. It is a diagnostic aid, not a proper fix. The diff for the maintainer's retimer.c bail-out is a separate file, see [docs/LOG.md](docs/LOG.md). With Secure Boot the rebuilt module must be signed with an enrolled key. Replacing your Thunderbolt driver is at your own risk.

## 日本語の要約

2 台を USB4 v2（背面・80 Gbps）で直接つなぐと、挿したあとに口が戻らなくなることがあります（再起動するまで）。抜き差しでも、起動後の最初の挿しでも起きます。

- 挿した直後に接続が一度切れます。標準のドライバは、リタイマー（信号の中継部品）を読んでいる最中に切れて、戻りません。
- 読む前に 0.3〜1 秒待つか、読まないようにすると、試した回はすべて戻りました。
- **ケーブルを挿したまま起動すると、立ちました**（2 本の構成で起動 5 回中 5 回）。
- 2 本のうち 1 本を挿し直すと、その線は戻らず、触っていない線も一瞬切れました（1 回）。
- 前面の USB4（AMD）では起きていません。原因は特定していません。試した回数は少なく、2 台 1 組の結果です。

## License

Patch: GPL-2.0 (same as the kernel). Text and logs: MIT.
