#!/bin/sh
set -eu
m() { iptables -t mangle "$@"; }
case "$1" in
stop)
  while m -D PREROUTING -i br-lan -j MTWIFI 2>/dev/null; do :; done
  m -F MTWIFI 2>/dev/null || :
  m -X MTWIFI 2>/dev/null || :
  ip rule del pref 99 fwmark 0x4000/0x4000 lookup 199 2>/dev/null || :
  ip route del local default dev lo table 199 2>/dev/null || :
  ;;
start)
  ip route replace local default dev lo table 199
  ip rule show | grep -q 'fwmark 0x4000/0x4000 lookup 199' ||
    ip rule add pref 99 fwmark 0x4000/0x4000 lookup 199
  m -N MTWIFI 2>/dev/null || m -F MTWIFI
  for net in 0.0.0.0/8 10.0.0.0/8 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 224.0.0.0/4 240.0.0.0/4; do
    m -A MTWIFI -d "$net" -j RETURN
  done
  m -A MTWIFI -m addrtype --dst-type LOCAL -j RETURN
  for proto in udp tcp; do
    m -A MTWIFI -p "$proto" ! --dport 53 -j TPROXY --on-port 7893 --tproxy-mark 0x4000/0x4000
  done
  m -C PREROUTING -i br-lan -j MTWIFI 2>/dev/null || m -A PREROUTING -i br-lan -j MTWIFI
  ;;
*) exit 2;;
esac
