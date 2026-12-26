#!/bin/sh
set -eu
[ "${1:-}" = archive ] || { echo '请先按 README 恢复原网络配置，再执行 sh uninstall.sh archive'; exit 1; }
if uci -q get firewall.mtwifi >/dev/null || uci show dhcp | grep -q '127.0.0.1#5453'; then
  echo '请先撤销模板的 UCI 接入'; exit 1
fi
[ -x /etc/init.d/mtwifi ] && [ -d /etc/mtwifi ] || exit 1
dest="/etc/mtwifi.saved.$(date +%s)"
[ ! -e "$dest" ] || exit 1
/etc/init.d/mtwifi disable
/etc/init.d/mtwifi stop
mv /etc/init.d/mtwifi /etc/mtwifi/service.saved
mv /etc/mtwifi "$dest"
echo "已归档到 $dest，含私密配置，请妥善保管。"
