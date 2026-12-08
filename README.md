# AntigravityRemote — 云端打包 IPA

两个 SwiftUI 应用（iOS 17+，Bundle ID 均为 com.antigravity.remote），通过 GitHub Actions 的 macOS 机器用 xcodebuild 打包为**未签名 IPA**：

- `apps/AntigravityRemote-iOS/`：Mac 桥接版
- `apps/AntigravityRemote-LinuxBridge/`：Linux agy 桥接版

推送到 main 或手动触发 Actions 后，在该次运行的 Artifacts 里下载 `ipas`，内含两个 .ipa。
未签名 IPA 装机前需再用 Apple ID 签名（AltStore / SideStore / xtool 等）。
