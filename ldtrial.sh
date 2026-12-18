#!/bin/bash
# ldtrial.sh - record the state right after a plug and, if port 1 is dead, try the LD toggle (2026-12-19).
# Usage (as a normal user with sudo): bash ldtrial.sh <label> [wait seconds, default 5]
#   1) wait, print link of both ports and LANE_ADP_CS_1 / PORT_CS_1 (tbdump)
#   2) if usb4_port1 is "none": LD=1, 1 s, LD=0 through usb4_port1/lane_disable (see lane-disable-sysfs.diff)
#   3) wait 6 s and print again. dmesg is saved to ~/w_ld/<label>.dmesg.gz (redact before sharing).
set -u
L=${1:?label}; W=${2:-5}; T=$HOME/w_tbtrace; O=$HOME/w_ld; mkdir -p "$O"
P=/sys/bus/thunderbolt/devices/0-0
st(){ echo "[$1] port1=$(cat $P/usb4_port1/link) port3=$(cat $P/usb4_port3/link) lane1=$(sudo -n $T/tbdump -r 0 -a 1 -N 1 LANE_ADP_CS_1) lane3=$(sudo -n $T/tbdump -r 0 -a 3 -N 1 LANE_ADP_CS_1) pcs1=$(sudo -n $T/tbdump -r 0 -a 1 -N 1 PORT_CS_1) pcs3=$(sudo -n $T/tbdump -r 0 -a 3 -N 1 PORT_CS_1)"; }
sleep "$W"
st before
if [ "$(cat $P/usb4_port1/link)" = "none" ]; then
  echo "DEAD -> LD toggle on adapter 1"
  echo 1 | sudo -n tee $P/usb4_port1/lane_disable >/dev/null; sleep 1; echo 0 | sudo -n tee $P/usb4_port1/lane_disable >/dev/null
  sleep 6; st after
  if [ "$(cat $P/usb4_port1/link)" = "none" ]; then echo "RESULT: not revived"; else echo "RESULT: REVIVED"; fi
else
  echo "RESULT: link is up (no LD needed)"
fi
sudo -n dmesg | gzip > "$O/$L.dmesg.gz"
