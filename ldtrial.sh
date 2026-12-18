#!/bin/bash
# ldtrial.sh — 挿した直後の状態を記録し、固まっていれば LD の入れ替えを試す（2026-12-19・W-317）。
# 使い方（1号機・一般ユーザー）： bash ldtrial.sh <ラベル> [待ち秒=5]
#   1) 5 秒待って両口の link と LANE_ADP_CS_1・PORT_CS_1 を出す  2) 口1が none なら usb4_port1 で LD=1→1秒→LD=0  3) 6 秒待って再度出す
# dmesg は ~/w_ld/<ラベル>.dmesg.gz に保存（外へ出す前に redact_log.py）。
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
