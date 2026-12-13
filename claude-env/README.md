# Claude 上网环境配置包

给新电脑（公司电脑等）复现这套环境用。按顺序做，每步都有验证方法。

包含的东西：

| 文件 | 作用 |
|---|---|
| `verge-claude-groups.yaml` | Clash Verge 分组增强：新建 `Claude` 分组，只含一个节点 |
| `verge-claude-rules.yaml` | Clash Verge 规则增强：Claude/Anthropic 域名全部指向 `Claude` 分组 |
| `killswitch-on.cmd` / `.ps1` | 防火墙断线保护：代理挂掉就断网，不会裸奔 |
| `killswitch-off.cmd` / `.ps1` | 上面那个的回滚 |

---

## 前提

1. 已装 **Clash Verge Rev**，开了 **TUN 模式**
2. 用的**同一家机场订阅**，节点名里有 `🇺🇲 美国A01 | IEPL | x1.5`

> 换机场 / 节点改名的话，第 1 步的 YAML 里那行节点名要跟着改。名字对不上，mihomo 会因为"分组引用了不存在的节点"导致整份配置校验失败。

---

## 第 1 步：加 Claude 分组和规则

**不能直接把 yaml 文件拷进 Verge 目录** —— 每个安装实例的配置文件名（uid）是随机生成的，拷进去也不会被识别。必须这样：

1. Verge → 订阅页 → **新建** → 类型选 **Groups（分组）**
2. 打开新建出来的那张卡片（右键 → 编辑），把 `verge-claude-groups.yaml` 的全部内容粘贴进去，保存
3. 同样新建一个 **Rules（规则）** 类型，粘贴 `verge-claude-rules.yaml` 的内容，保存
4. 回到**主订阅配置**卡片 → **编辑**（齿轮）→ 在 `groups` 和 `rules` 两个下拉里，分别选中刚建的两个配置
5. 保存，然后对主配置**右键 → 重新启用**（或点右上角刷新）

**验证**：切到"代理"页，应该能看到一个 `Claude` 分组，里面只有一个 `🇺🇲 美国A01` 节点，且已被选中。

---

## 第 2 步：防火墙断线保护（可选，看第 5 节再决定要不要做）

1. 确认 Clash Verge 正在运行、TUN 已开启
2. **双击 `killswitch-on.cmd`**，UAC 弹窗点"是"
3. 看黑窗口最后几行

**成功的样子**：

```
--- step 5: post-check ---
PASS - exit IP: x.x.x.x
```

**失败的样子**：

```
FAIL - <错误>
Reverting automatically so you are not left offline...
Reverted.
```

看到 FAIL 说明规则没覆盖住，但它**已经自动回滚了，你不会断网**。把 FAIL 后面那行发回来再修。

**验证它真的生效**（这步别跳过）：

1. 任务管理器 → 详细信息 → 找到 `verge-mihomo.exe`
   - **认准路径**是 `C:\ProgramData\clash-verge-service\cores\verge-mihomo.exe`
   - 结束这个进程
2. 立刻刷新任意网页 → **应该打不开**
3. 重新打开 Clash Verge，网络恢复

如果结束内核后还能上网，说明规则没生效。

**回滚**：双击 `killswitch-off.cmd`。

---

## 第 3 步（可选）：DNS 加固

Clash Verge → 设置 → DNS，把 `8.8.8.8` 这种明文 DNS 删掉，只留加密的：

```yaml
nameserver:
  - https://doh.pub/dns-query
  - https://dns.alidns.com/dns-query

default-nameserver:
  - 223.5.5.5
  - 119.29.29.29
```

作用：明文 DNS 在国内会被运营商劫持篡改，换成 DoH 后就劫持不了。**跟 Claude 无关**，纯粹是上网稳定性。

另外把网卡的 DNS 改回"自动获取"：

```powershell
Set-DnsClientServerAddress -InterfaceAlias "WLAN" -ResetServerAddresses
```

（`WLAN` 换成实际网卡名，有线的话通常是 `以太网`）

---

## 第 4 步（可选）：浏览器

1. Brave 设置 → 隐私 → **关闭 WebRTC**（防真实 IP 泄露）
2. 关掉不需要的扩展

想看实际暴露了什么，用 Brave 打开 <https://browserleaks.com/webrtc>，不该出现你当地运营商的地址。

---

## 第 5 节：公司电脑特别注意

**动手前先判断这三件事，任何一条命中就别做第 2 步。**

1. **电脑受 IT 管控吗？** 公司电脑通常装了 MDM/EDR，防火墙策略被 IT 管理。你改成"默认阻止出站"可能：
   - 被安全软件判定为异常并还原
   - 直接被 IT 告警
   - 让公司 VPN、内网服务、共享打印机失效
2. **需要连内网吗？** 脚本放行了 `LocalSubnet`（同一网段），但跨网段的公司内网资源会被拦。有办公系统、内网 OA 的话先别上。
3. **装了其他 VPN 吗？** 企业 VPN 客户端、其他代理软件会被默认阻止出站直接打死。

**保守做法**：公司电脑只做第 1 步（分组和规则），跳过防火墙那一套。第 1 步风险为零，只影响 Clash 的路由选择。

---

## 附：这套配置解决什么问题

| 通道 | 处理方式 |
|---|---|
| IPv6 泄露真实地址 | 本机无全局 IPv6，不存在此路径 |
| WebRTC 泄露内网地址 | 浏览器关掉 WebRTC |
| DNS 泄露 | Claude 域名走域名规则，本地不解析；明文 DNS 换 DoH |
| Accept-Language 暴露中文 | 浏览器语言设为英文优先 |
| 代理意外断连导致直连 | 防火墙默认阻止出站（第 2 步） |
| 节点被误切到 DIRECT 或脏节点 | Claude 专用分组，固定单节点（第 1 步） |

---

## 出问题时

| 现象 | 原因 | 处理 |
|---|---|---|
| Verge 报配置校验失败 / 起不来 | 分组里的节点名和订阅对不上 | 改 `verge-claude-groups.yaml` 里的节点名 |
| 双击 cmd 无反应 / 窗口一闪没了 | 没提权 | 用管理员终端跑 `powershell -ExecutionPolicy Bypass -File .\killswitch-on.ps1` |
| killswitch-on 报 "TUN adapter 'Mihomo' not found" | TUN 没开，或网卡名不叫 Mihomo | 先开 TUN；网卡名不同就改脚本里的 `$tun` |
| 开了 kill switch 后开机上不了网 | Clash 还没启动 | 正常现象，启动 Clash 即恢复。急用就双击 `killswitch-off.cmd` |
| 杀了内核后断网，重启 Clash 也不好 | TUN 网卡残留 | 管理员终端 `Restart-Service clash_verge_service` |
