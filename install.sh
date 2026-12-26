#!/bin/sh
set -eu
umask 077
cd "$(dirname "$0")"
fail() { echo "$*" >&2; exit 1; }
case "${1:-check}" in check|install) ;; *) fail 'sh install.sh [check|install]';; esac
[ -f config.yaml ] || fail '请先复制模板为 config.yaml'
if grep -q REPLACE_ config.yaml; then fail '请替换所有占位符'; fi
[ -f /etc/openwrt_release ] && [ "$(id -u)" = 0 ] || fail '仅支持 OpenWrt root'
for c in fw3 iptables ip6tables ip uci netstat; do command -v "$c" >/dev/null || fail "缺少 $c"; done
[ -x /usr/bin/mihomo ] && [ -x /usr/bin/lua ] || fail '缺少 mihomo 或 lua'
/usr/bin/lua -e 'require("socket"); assert(loadfile("files/relay.lua"))'
ip link show br-lan >/dev/null
[ ! -e /etc/mtwifi ] && [ ! -e /etc/init.d/mtwifi ] || fail '拒绝覆盖已有安装'
if uci -q get firewall.mtwifi >/dev/null || iptables -t mangle -S MTWIFI >/dev/null 2>&1; then fail '存在同名规则'; fi
if netstat -ln | grep -Eq ':(7893|1053|5453) '; then fail '需要的端口已占用'; fi
if ip rule show | grep -Eq '^99:|lookup 199|fwmark 0x4000' || [ -n "$(ip route show table 199 2>/dev/null)" ]; then fail '策略路由冲突'; fi
for db in geoip.dat geosite.dat; do [ -s "$db" ] || fail "缺少 $db"; done
/usr/bin/mihomo -t -d "$PWD" -f "$PWD/config.yaml"
echo '基础检查通过。仍需人工确认防火墙、DNS 和固件兼容性。'
[ "${1:-check}" = install ] || exit 0
mkdir /etc/mtwifi
cp config.yaml geoip.dat geosite.dat files/guard files/relay.lua files/tproxy.sh /etc/mtwifi/
chmod 600 /etc/mtwifi/config.yaml
chmod 700 /etc/mtwifi/guard /etc/mtwifi/tproxy.sh
cp files/service /etc/init.d/mtwifi
chmod 700 /etc/init.d/mtwifi
echo '文件已安装。未启用服务，未改动 UCI。请按 README 完成接入。'
