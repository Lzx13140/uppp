# PCWake · 开关机

一个只有两个按钮的 iOS 应用：

- **启动**：向局域网发送 Wake-on-LAN 魔术包，唤醒电脑；
- **关闭**：由家里常开的服务器通过 SSH 执行关机命令。

未签名构建，配合 TrollStore 安装。

## 工作原理

```
iPhone ──HTTPS──> 反向代理 ──> wol-helper（常开服务器）
                                   ├─ 魔术包 ──> 电脑（唤醒）
                                   └─ SSH ─────> 电脑（关机）
```

`wol-helper` 提供三个接口：

| 路径 | 作用 |
|---|---|
| `/wake` | 向局域网广播魔术包 |
| `/shutdown` | 通过 SSH 执行关机 |
| `/state` | 返回电脑是否在线，以及 `uptime`（已开机秒数）/ `boot_time`（开机时间戳） |
| `/status` | 返回服务状态 |

## 服务器侧

用 Docker 运行 `wol-helper`（host 网络），并在反向代理里加一条路径指向它，例如：

```
location ^~ /wake/api/ {
    proxy_pass http://<助手地址>:<端口>/;
}
```

需要的环境变量：

| 变量 | 说明 |
|---|---|
| `WOL_TOKEN` | 访问令牌，自行生成随机串 |
| `WOL_MAC` | 电脑网卡的 MAC 地址 |
| `WOL_BROADCASTS` | 局域网广播地址，逗号分隔 |
| `PC_HOST` / `PC_USER` | 关机时 SSH 连接的目标与用户名 |

## 电脑侧准备（只需一次）

1. 以管理员身份运行 `启用远程关机.ps1`：
   - 安装 OpenSSH Server；
   - 设为开机自启；
   - 只对局域网放行 22 端口；
   - 写入服务器的公钥；
2. 在 BIOS 中打开 **Power On By PCI-E / Wake on LAN**，并关闭 **ErP**，否则关机后网卡没有待机电，无法唤醒；
3. 关闭 Windows 快速启动（`控制面板 → 电源选项 → 选择电源按钮的功能`）。

## 构建 IPA

1. 在 GitHub 新建仓库，把本目录内容推到根目录；
2. Actions → **Build unsigned IPA** → Run workflow；
3. 完成后在 Artifacts 下载产物，解压得到 `PCWake.ipa`；
4. 传到 iPhone，用 TrollStore 打开安装。

## 首次使用

打开 App → 右下角「设置」，填入：

- **服务地址**：反向代理后的接口前缀，填到 `/wake/api` 为止；
- **访问令牌**：服务器上设置的 `WOL_TOKEN`。

两项都保存在 UserDefaults，重装前不会丢失。
