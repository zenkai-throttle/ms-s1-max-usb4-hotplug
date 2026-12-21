# USB4 v2 host-to-host: the port that does not come back after replug

Two **MINISFORUM MS-S1 MAX (AMD Ryzen AI Max+ 395)** boxes, connected through their rear **Intel JHL9580** USB4 v2 ports on Linux. After a cable is plugged in, the port often stays dead until reboot.

| Where to go | What is there |
|---|---|
| this page | the findings in one screen |
| [REPRODUCE.md](REPRODUCE.md) | how to try it yourself |
| [docs/LOG.md](docs/LOG.md) | every test, in date order, with tables |
| [logs/](logs/) | kernel logs and traces |

This is a measurement log by one person with an AI coding assistant (Claude Code). A human operated the machines and did the replugging. We do **not** claim to know the root cause.

## Findings

1. **What fails.** Shortly after a plug (about 90-150 ms) an unplug event arrives although nobody pulled the cable. With the stock driver it lands while the retimer scan is using the sideband, and the port stays at `link=none`, adapter state 1.
2. **The drop itself is not caused by the scan.** With the scan skipped the link still drops once, then comes back 164-169 ms later.
3. **Delaying or skipping the scan avoided the dead port** in every run tried that way (diagnostic patch, not a fix).
4. **It does not need a second host.** It also happens with one box, rear port to rear port.
5. **Cables already plugged at boot come up.** In the two-cable setup: both links up in 2 of 2 boots.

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
| Loopback (one box), first plug after boot | 10 boots | 4 dead, 6 up |
| Loopback, replug after the link had been up | 9 | 9 dead |
| Loopback with the maintainer's `retimer.c` bail-out patch | first plug 1 / replug 1 | up / dead |

### Works

| Situation | Runs | Result |
|---|---|---|
| Two crossed cables, plugged **before** boot | 2 boots | both links up |
| 300 ms / 1000 ms delay before the retimer scan | 10 / 36 | no dead port |
| Retimer scan skipped | 7 | no dead port |
| Front USB4 (AMD) ports | 8 | no dead port |

### Recovering a dead port

| Method | Result |
|---|---|
| Reboot | recovered every time it was tried |
| `LANE_ADP_CS_1.LD` = 1, 1 s, 0 (port dead after the first plug) | 3 of 3 revived |
| Same (port dead after a replug) | 1 of 8 revived |
| Replug, NHI unbind/bind, `PORT_CS_19.DPR`, router offline/online | did not recover |

With two links up, `thunderbolt_net` gave 45.7 Gbit/s over both at once (16-29 Gbit/s on one, TCP).

## 日本語の要約

2 台を USB4 v2（背面・80 Gbps）で直接つなぐと、挿したあとに口が戻らなくなることがあります（再起動するまで）。抜き差しでも、起動後の最初の挿しでも起きます。

- 挿した直後に接続が一度切れます。標準のドライバは、リタイマー（信号の中継部品）を読んでいる最中に切れて、戻りません。
- 読む前に 0.3〜1 秒待つか、読まないようにすると、試した回はすべて戻りました。
- **ケーブルを挿したまま起動すると、立ちました**（2 本の構成で起動 2 回中 2 回）。
- 2 本のうち 1 本を挿し直すと、その線は戻らず、触っていない線も一瞬切れました（1 回）。
- 前面の USB4（AMD）では起きていません。原因は特定していません。試した回数は少なく、2 台 1 組の結果です。

## Setup

| Item | Value |
|---|---|
| Boxes | 2 x MS-S1 MAX, BIOS 1.09 and 1.12, both on defaults |
| Rear ports | JHL9580 `8086:5781` (rev 84), NVM 61.83; no retimer devices show up in sysfs for these ports |
| OS / kernel | Ubuntu 26.04.1 / `7.3.0-1004-oem` |
| Cables | 2 x 80 Gb/s Thunderbolt 5, rear to rear, `thunderbolt_net` |

## Test patch

[xdomain-retimer-delay.diff](xdomain-retimer-delay.diff) (GPL-2.0, against Ubuntu `linux-oem-7.3 7.3.0-1004.4`, `drivers/thunderbolt/tb.c`) adds two module parameters:

- `thunderbolt.xdomain_retimer_delay_ms` — wait before reading retimers when the other end is another host (0 = original behaviour)
- `thunderbolt.xdomain_skip_retimer` — do not read them at all

It sleeps while holding `tb->lock`. It is a diagnostic aid, not a proper fix. The diff for the maintainer's retimer.c bail-out is a separate file, see docs/LOG.md. With Secure Boot the rebuilt module must be signed with an enrolled key. Replacing your Thunderbolt driver is at your own risk.

## License

Patch: GPL-2.0 (same as the kernel). Text and logs: MIT.
