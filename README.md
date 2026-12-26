# GL-MT3600BE Wi-Fi 与 Mihomo 配置笔记

这份公开笔记记录一台 GL-MT3600BE 的双频无线设置、链式代理、DNS 转发和故障关闭策略。仓库只提供文档。恢复设备需要自行保存加密的离机配置备份，并核实回滚脚本指向的版本。

## 连接与无线参数

| 参数 | 2.4 GHz | 5 GHz |
|---|---|---|
| SSID | Example-WiFi | Example-WiFi-5G |
| 无线设备 | MT7993_1_1 | MT7993_1_2 |
| 接口 | ra0 | rai0 |
| 模式 | AP · EHT40 | AP · EHT80 |
| 信道 | auto | auto |
| 加密 | WPA2-AES · psk2+ccmp | WPA2/WPA3 · sae-mixed |
| 管理帧保护 | 可选 · ieee80211w=1 | 可选 · ieee80211w=1 |
| 客户端隔离 | 关闭 | 关闭 |
| 网络 | lan / br-lan | lan / br-lan |

访客、IoT 和 MLO 均关闭。透明代理仅接管 br-lan。路由器重启时，终端可能转连其他网络，请检查自动加入设置。

## 网络路径

- 主网 TCP/UDP 经 TPROXY 7893 交给 Mihomo。规则模式下国内域名或国内 IP 直连，其他流量默认走 PROXY。
- PROXY 只有 EXIT。实际连接顺序为设备 → 路由器 → RELAY → EXIT → 目标。EXIT 设置 `dialer-proxy: RELAY`。更换中转改 RELAY，更换最终节点改 EXIT。固定节点不保证供应商永不换 IP。
- DNS 由 dnsmasq 53 → 本机 Lua dnsrelay 5453 → Mihomo UDP 1053 处理。客户端可使用 TCP 和 UDP。旧版 dnsproxy 已退出这条链路。
- IPv6 内核关闭。LAN、Guest、IoT 到 WAN 的直接转发禁用。独立防火墙阻止未经接管的跨接口转发。预期节点故障时国外断网，Mihomo 整体停止时公网断网。

## 恢复与维护

1. 用有线 LAN 准备管理通道，先保存故障现场配置。仅能通过 Wi-Fi 管理时避免重载防火墙或重启。
2. 确认机型、固件、Mihomo、Lua 和 LuaSocket 兼容，核对最终备份目录。跨固件版本不要直接覆盖整套配置。
3. 对照下表恢复相关文件，核对权限、启动项及防火墙加载顺序。保持 Mihomo 目录 0700、配置文件 0600。先确认管理通道和自动回滚可用。
4. 依次验证 Wi-Fi、管理地址、DNS、国内外访问和出口。故障与恢复测试安排在维护窗口。

| 功能 | 路由器文件 |
|---|---|
| 无线、网络、DHCP、防火墙 | `/etc/config/wireless`、`network`、`dhcp`、`firewall`（同目录） |
| 独立阻断与透明代理 | `/etc/firewall.guard`、`/etc/firewall.user`、`/etc/mihomo/tproxy.sh` |
| 节点、规则及启动 | `/etc/mihomo/config.yaml`、`/etc/init.d/mihomo` |
| DNS 转发 | `/usr/share/dnsrelay/dnsrelay.lua`、`/etc/init.d/dnsrelay` |
| IPv6 | `/etc/sysctl.d/99-disable-ipv6.conf`、`/etc/config/glipv6` |

## 第三轮验收记录

此前 72 组 DNS 查询符合预期，512 字节截断后可通过 TCP 取得完整答案。在 Mac 上将 ROUTER 设为实际网关地址后，可复查普通查询与大响应回退。

```sh
dig @"${ROUTER:?请先设置网关地址}" claude.ai A +tcp
dig @"${ROUTER:?请先设置网关地址}" google.com TXT +bufsize=512
dig @"${ROUTER:?请先设置网关地址}" org DNSKEY +noedns
```

大响应若出现截断，应自动重试并最终返回 NOERROR。完整恢复、启动瞬间及单节点故障未在本轮复测。
