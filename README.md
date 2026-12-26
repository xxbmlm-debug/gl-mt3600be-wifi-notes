# GL-MT3600BE · Mihomo 路由器模板

给已配置好 VLESS Reality 服务端的用户。支持单出口或两跳链路，默认国内域名和中国 IP 直连，其他流量经 EXIT。只接管主网 br-lan 的 IPv4 TCP/UDP。无需把自己的节点参数提交到 GitHub。

**状态：实验版，未在空白路由器实装。** [原环境配置与验收记录](docs/reference.md) 来自另一套已部署环境。公开版重写了脚本，不能沿用原环境的验收结论。没有内置节点、二进制、地理数据库或 Wi-Fi 密码。

## 1 · 准备

- 目标为 OpenWrt **fw3 / iptables**，路由器需有 br-lan、dnsmasq、procd、ip、netstat、ip6tables、TPROXY、addrtype 和策略路由支持。fw4/nftables、其他透明代理共存及 GL 插件占用 5453 的环境暂不支持。
- 预装可信来源的 `/usr/bin/mihomo`、`/usr/bin/lua`、LuaSocket。准备兼容的 `geoip.dat` 和 `geosite.dat`，核对来源与校验值。确认存储空间足够容纳两份数据库。
- 通过 GitHub 的 **Use this template** 创建副本或下载 ZIP。将解压后的文件夹放到路由器私有目录，进入该目录，放入两个数据库文件。先准备有线管理和离机备份。请勿在仅靠当前 Wi-Fi 远程管理时切换网络。
- 确认标记位 0x4000、策略路由优先级 99、表 199 可用。检查反向路径过滤、VPN、硬件加速和流量卸载是否影响透明代理。请勿在已运行原版的路由器上叠加安装。

## 2 · 填写节点

在路由器上执行，已有配置时不要覆盖。

```sh
umask 077
test -e config.yaml || cp config.example.yaml config.yaml
vi config.yaml
```

| 使用方式 | 修改 config.yaml |
|---|---|
| 一台 VPS | 删除整个 RELAY 节点和 EXIT 下的 `dialer-proxy: RELAY`，只填 EXIT |
| 两台 VPS | 保留两个节点，分别填参数。顺序为客户端 → RELAY → EXIT |
| 其他协议 | 按服务端替换整个节点块，保留逻辑名称和对应的链式关系。确认 UDP 支持 |

把所有 REPLACE_ 占位符换成自己的服务器 IPv4、UUID、SNI、Reality **公钥**和 short-id。两处 443 也要按实际端口修改。不要填服务器私钥。模板假设 TCP + Vision，服务端必须匹配。普通裸 VPS 需要先配置服务端。

```sh
sh install.sh check
sh install.sh install
```

默认只检查依赖、端口、部分路由冲突并调用 Mihomo 校验配置。install 只复制文件，不自动切换网络。检查通过不代表节点可用。不要把实际参数写入示例文件或强制添加被忽略的文件。

## 3 · 接入网络（有线维护窗口）

1. 先保存完整系统备份到可信离线介质，确认有本机恢复路径。确认 UCI 无待提交改动。以下命令在路由器上执行一次，保存原始配置。
   ```sh
   (set -e; umask 077; mkdir /root/mtwifi-before
   for f in firewall dhcp network; do cp "/etc/config/$f" /root/mtwifi-before/; done)
   ```
   备份出错立即停止。另行记录厂商界面和内核设置。
2. 在管理界面保留 LAN 到路由器的管理和 DNS 输入，关闭 LAN、Guest、IoT 到 WAN 的直接转发、软件和硬件流量卸载。关闭 WAN6、RA、DHCPv6 和 IPv6 公网转发。保持 Guest、IoT 关闭。此时客户端公网可能中断。
3. 将保护脚本注册为最后一个 fw3 include，然后启动。每步检查结果，出错请停止并按下节恢复。
   ```sh
   uci set firewall.mtwifi=include
   uci set firewall.mtwifi.path=/etc/mtwifi/guard
   uci set firewall.mtwifi.reload=1
   uci commit firewall
   /etc/init.d/firewall reload
   /etc/init.d/mtwifi start
   netstat -ln | grep -E ':(1053|5453|7893) '
   ```
4. 确认只有一个主 dnsmasq 实例，且没有第三方 DNS 插件改写配置。以下命令会替换原有上游，包括自定义域名转发。有特殊需求请手工合并，检查没有额外备用上游。
   ```sh
   uci set 'dhcp.@dnsmasq[0].noresolv=1'
   uci -q delete 'dhcp.@dnsmasq[0].server'
   uci add_list 'dhcp.@dnsmasq[0].server=127.0.0.1#5453'
   uci commit dhcp
   /etc/init.d/dnsmasq restart
   ```
5. 从 LAN 客户端按下节验收，通过后才执行 `/etc/init.d/mtwifi enable`。重启后再次核对服务和规则顺序。

## 4 · 验收

- 路由器检查 `iptables -S FORWARD`、`ip6tables -S FORWARD`、`iptables -t mangle -S MTWIFI` 和 `ip rule`。网桥 DROP 应在相关放行规则前。确认管理后台仍可访问。
- 客户端设置 ROUTER 为实际网关，再执行以下查询。小缓冲遇到截断时应自动经 TCP 返回完整结果。
  ```sh
  dig @"${ROUTER:?请先设置网关}" example.org A +tcp
  dig @"$ROUTER" google.com TXT +bufsize=512
  dig @"$ROUTER" org DNSKEY +noedns
  dig @1.1.1.1 example.org A
  ```
- 检查内外网站、UDP、出口和 IPv6。分别测试节点中断、停止服务、重载和重启，持续观察是否意外直连。预期节点故障时代理流量失败，停止服务后主网公网转发被阻断。恢复后重新验证。
- 本机 Lua 转发为每种协议单进程串行处理，适合低负载。上游只用 UDP，无法保证所有大响应成功。53 重定向不控制所有加密 DNS。路由器自身流量、其他 Wi-Fi 和蜂窝网络不在保护范围。地理分类可能有误。

## 5 · 更换节点或卸载

换节点前私下备份 `/etc/mtwifi/config.yaml`。编辑后先运行 `/usr/bin/mihomo -t -d /etc/mtwifi -f /etc/mtwifi/config.yaml`，通过后再执行 `/etc/init.d/mtwifi restart` 并复测。

卸载会恢复原有联网策略，可能重新允许公网直连。先断开需要保护的终端。在有线管理下执行。仅当备份后没有其他需保留的网络改动时才整份恢复，否则手工合并。

```sh
(set -e
for f in firewall dhcp network; do test -s "/root/mtwifi-before/$f"; done
/etc/init.d/mtwifi stop
for f in firewall dhcp network; do cp "/root/mtwifi-before/$f" /etc/config/; done
sh uninstall.sh archive)
```

确认归档成功后恢复原有厂商及内核设置，在维护窗口重启以清除运行时规则。归档和备份含敏感信息，请加密保管。

## 许可

[MIT](LICENSE)。第三方软件和数据遵循各自许可。
