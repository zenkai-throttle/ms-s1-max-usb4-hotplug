# How to reproduce, and what we know (short version)

The overview and the result tables are in [README.md](README.md), the dated log in [docs/LOG.md](docs/LOG.md). This page is the part you need to try it yourself. Everything here is from a small number of runs on one pair of machines.

## Hardware and software

- 1 or 2 x MINISFORUM MS-S1 MAX (AMD Ryzen AI Max+ 395), rear USB4 v2 ports = Intel JHL9580 `8086:5781` (NVM 61.83). BIOS 1.09 / 1.12.
- Ubuntu Server 26.04.1, `linux-oem-7.3` `7.3.0-1004.4` (stock `thunderbolt` module), `thunderbolt.dyndbg=+p` on the kernel command line.
- 80 Gb/s Thunderbolt 5 cable (a 40 Gb/s USB4 cable also dropped in the one run we did).
- Tracing: `tbtrace` and `tbdump` from [intel/tbtools](https://github.com/intel/tbtools).
- With one machine only: cable from rear port `0:1` to rear port `0:3` (loopback).

## Steps

1. Boot with **nothing** on the two rear ports.
2. `sudo tbtrace clear; sudo tbtrace enable`
3. Plug the cable in (two machines, or the two rear ports of one).
4. Wait a few seconds. **`sudo tbtrace disable` first**, then `sudo tbtrace dump -vv > trace.txt` (dumping with tracing on adds its own traffic and can drain the start of the buffer).
5. `dmesg`, and `cat /sys/bus/thunderbolt/devices/0-0/usb4_port*/link` (`usb4` = up, `none` = dead).
6. Replug test: pull one end, plug it again after 5-10 s, and repeat steps 2-5.
7. If a port is dead: `sudo tbdump -r 0 -a 1 -N 1 -vv PORT_CS_1` and `... LANE_ADP_CS_1` (also `-a 3`).

Workaround seen so far: with both machines' cables **already in at boot**, both links came up (two crossed cables, 5 of 5 boots). Plugging one of them again afterwards left it dead (one run).

## What you see when it fails

```
hot plug event on 0:1
0:1: hotplug: scanning
0:1: is connected, link is up (state: 2)
0:1: reading NVM authentication status of retimers
hot unplug event on 0:1          <- about 90-150 ms after the plug, nobody pulled it
0:1: disabling sideband transactions   (about 0.5-0.6 s)
0:1: hotplug: no switch found          (about 1.1 s)
```

After that no further hot plug event arrives and the port stays at `link=none`, adapter state 1 (Training). `PORT_CS_1` on adapter 1 keeps `Pending=1` and does not clear (`0x81220408` with the stock driver, `0x80120408` with the bail-out patch). A reboot always recovered a dead port. Replug, NHI unbind/bind, `PORT_CS_19.DPR` port reset and runtime-PM changes did not. A `LANE_ADP_CS_1.LD` toggle revived a port that was dead after the first plug after boot (3 of 3), and rarely one that was dead after a replug (1 of 8); see docs/LOG.md.

## Results so far

See the tables in [README.md](README.md#results).

The drop about 100 ms after the plug is **not** caused by the retimer read: with the scan skipped it still happens, and recovers 164-169 ms later. With the stock driver the drop lands while a sideband transaction is pending, and the port does not recover. It also happens without a second host (loopback). We do not know what causes the drop (PD firmware has not been checked).

## Files

| What | Where |
|---|---|
| Test patch: delay / skip retimer scan in the XDomain path | [xdomain-retimer-delay.diff](xdomain-retimer-delay.diff) |
| Maintainer's bail-out patch adapted to 7.3.0-1004 | [mika-retimer-timeout-bailout.diff](mika-retimer-timeout-bailout.diff) |
| Stock vs bail-out patch, loopback (2026-12-18) | [logs/mika-patch-20261218/](logs/mika-patch-20261218/) |
| First plug trace (stock, two machines) | [logs/tbtrace-20261217/](logs/tbtrace-20261217/) |
| LD-toggle patch (sysfs file) and logs | [lane-disable-sysfs.diff](lane-disable-sysfs.diff), [logs/ld-20261219/](logs/ld-20261219/) |
| Two crossed cables: boot with cables in, replug one | [logs/rear-cross-20261221/](logs/rear-cross-20261221/) |
| Everything else | [logs/](logs/) |

Logs: MAC addresses, serial numbers, UUIDs, router UIDs and host names redacted. Timestamps are seconds since boot, or `unit1` JST / `unit2` UTC in the older logs.

Happy to run any other patch or trace on these machines.
