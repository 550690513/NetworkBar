# NetworkBar

![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-black) ![Swift](https://img.shields.io/badge/Swift-5.9-orange) ![License](https://img.shields.io/badge/license-MIT-blue)

轻量的 macOS 菜单栏网速监控：状态栏实时显示下载/上传速率，内置最长 24 小时的历史仪表盘。原生 Swift + AppKit/SwiftUI，零第三方依赖。

[English](README_EN.md)

## 特性

- 状态栏同时显示 ↓ 下载 / ↑ 上传速率，每秒刷新
- 设置窗口内置 **仪表盘**：过去最长 24h 的网速折线图
  - 上传/下载双曲线，鼠标悬浮查看任意时刻的数值
  - 数据不满 24h 时窗口自适应放大，攒满后按约 7.2 分钟均值聚合
  - 超过 24h 的历史数据自动清除
- 登录自启动（基于 SMAppService）
- 只统计物理网卡（`en*`），排除回环、VPN（utun）、网络共享等虚拟接口，避免重复计数
- 完全离线：无网络请求，不收集任何数据

## 截图

![仪表盘 - 浅色](docs/screenshot-light.png)

![仪表盘 - 深色](docs/screenshot-dark.png)

![起步阶段](docs/screenshot-recent.png)

## 构建与运行

要求 macOS 13+，Swift 5.9+（Xcode Command Line Tools 即可）。

```bash
./scripts/make_app.sh       # 编译（release）并打包出 build/NetworkBar.app
open build/NetworkBar.app   # 启动，菜单栏出现 ↓/↑ 速率
```

菜单栏图标右键菜单：关于 / 设置（`⌘,`）/ 退出。

## 工作原理

- **采样**：每秒读取路由 socket（`NET_RT_IFINFO2`，即 `netstat -ib` 的数据源），
  接口名来自 `getifaddrs`，按接口 index 关联，字节计数只累加处于 UP 状态的 `en*` 接口。
- **计数器回绕**：实测内核在 IFINFO2 消息里把 `ifi_ibytes` 截断成 32 位，
  因此用模 2³² 差值计算速率（每秒流量远小于 4GB，模差恒等于真实增量）。
- **仪表盘**：样本只存内存（最多 86400 条 × 24B ≈ 2MB），渲染前按 200 桶均值聚合；
  显示窗口从数据起点自适应扩展到 24h 封顶。
- **隐私**：不访问网络，不读写任何用户数据，无沙盒/特殊权限要求。

## 项目结构

```
Sources/NetworkBar/
├── main.swift           # 应用入口（accessory，无 Dock 图标）
├── AppDelegate.swift    # 状态栏渲染、采样循环、设置窗口
├── NetworkStats.swift   # 路由 socket 采样
├── SpeedHistory.swift   # 24h 历史样本与自动清理
├── DashboardView.swift  # 仪表盘折线图（Swift Charts）
├── SettingsView.swift   # 设置界面
├── SpeedFormatter.swift # 速率格式化
scripts/
├── make_app.sh          # 编译并打包 .app（含图标、签名）
└── make_icon.swift      # 重新生成应用图标
```

## 调试

```bash
NETWORKBAR_DEBUG=1 build/NetworkBar.app/Contents/MacOS/NetworkBar   # 每秒打印采样值
swift scripts/make_icon.swift Resources/AppIcon.icns                # 重新生成图标
```

## 许可证

[MIT](LICENSE)
