# Antigravity Remote (iOS 原生 SwiftUI 客户端 + Mac 桥接端)

基于原生 SwiftUI (iOS 17+) 构建的 Antigravity 远程监控与任务派发客户端，完整还原工作台视觉风格：顶部设备状态胶囊、桌面端在线卡片、总览 / 模型 / 配额分段切换、模型配额池进度条、近 26 周活动热力图、Token 趣味统计、底部悬浮毛玻璃任务输入框与悬浮导航栏。

## 目录结构

- `AntigravityRemote.xcodeproj`：可直接用 Xcode 15/16+ 打开并编译运行到真机的 iOS 工程
- `AntigravityRemote/`：完整 SwiftUI 源码（工作台、远程会话、连接设置、网络状态实时监测、本地演示模式）
- `MacBridge/antigravity_bridge.py`：零第三方依赖的 Mac 端 Python 3 桥接服务
- `MacBridge/start_remote.sh`：一键启动脚本（自动生成 Bearer Token）

## 快速开始

### 1. 运行 iOS 应用
1. 解压后，在 Mac 上双击打开 `AntigravityRemote.xcodeproj`。
2. 在左侧选中项目根节点 -> **Signing & Capabilities** -> 选择你的 Apple ID 个人开发团队（修改 Bundle Identifier 为唯一值，如 `com.yourname.antigravity.remote`）。
3. 连接 iPhone 或选择 iOS 模拟器，按 `Cmd + R` 运行。
4. 首次打开默认开启「本地演示模式」，可直接体验完整工作台、热力图点击、模型切换和发起对话。

### 2. 连接你的 MacBook（含外网蜂窝网络远程访问）
1. 在 Mac 终端运行：
   ```bash
   chmod +x MacBridge/start_remote.sh
   ./MacBridge/start_remote.sh
   ```
2. **局域网访问**：在 iOS 应用的「设置」页关闭「本地演示模式」，填写 `http://<Mac局域网IP>:8765` 与终端打印的 `Bearer Token`，点击「测试桌面端连通性」。
3. **外网蜂窝网络访问（如截图中的 `外网远程 · 蜂窝网络`）**：
   - **Tailscale（推荐，最安全稳定）**：在 Mac 和 iPhone 上同时登录 Tailscale，服务器地址填写 `http://<Mac的100.x.y.z地址>:8765`。
   - **Cloudflare Tunnel**：在 Mac 上执行 `cloudflared tunnel --url http://localhost:8765`，将生成的 `https://*.trycloudflare.com` 填入 iOS 设置页即可。
