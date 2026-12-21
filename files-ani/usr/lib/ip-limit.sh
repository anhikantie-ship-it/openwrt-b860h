#!/bin/sh
# Limit tiap IP LAN min 4 Mbps maks 10 Mbps. Total cap 1000 Mbps
# (adapter USB gigabit) agar WAN paket 100 Mbps Ani tidak tercekik
# shaping tambahan; batas efektif hanya per IP maks 10 Mbps.
# (download di br-lan, upload di eth1). Bawaan firmware varian ani
# agar setelan Ani tidak hilang saat reflash.
PER_IP=4mbit
TOTAL=1000mbit
setup() {
  dev=$1; dir=$2
  tc qdisc del dev $dev root 2>/dev/null
  tc qdisc add dev $dev root handle 1: htb default 999
  tc class add dev $dev parent 1: classid 1:1 htb rate $TOTAL ceil $TOTAL
  tc class add dev $dev parent 1:1 classid 1:999 htb rate 1mbit ceil $TOTAL
  tc qdisc add dev $dev parent 1:999 handle 999: fq_codel
  i=100
  while [ $i -le 249 ]; do
    # HP Ani bebas limit (.115 dan .155)
    if [ $i -eq 115 ] || [ $i -eq 155 ]; then i=$((i+1)); continue; fi
    cid=$((i+1000))
    tc class add dev $dev parent 1:1 classid 1:$cid htb rate $PER_IP ceil 10mbit
    tc qdisc add dev $dev parent 1:$cid handle $cid: fq_codel
    if [ "$dir" = "dst" ]; then
      tc filter add dev $dev protocol ip parent 1: prio 1 u32 match ip dst 192.168.0.$i/32 flowid 1:$cid
    else
      tc filter add dev $dev protocol ip parent 1: prio 1 u32 match ip src 192.168.0.$i/32 flowid 1:$cid
    fi
    i=$((i+1))
  done
}
setup br-lan dst
setup eth1 src
# WAN kedua HG680P (eth2) bila adaptornya terpasang saat boot
[ -e /sys/class/net/eth2 ] && setup eth2 src
logger -t ip-limit "limit tiap IP min 4 Mbps maks 10 Mbps aktif"
