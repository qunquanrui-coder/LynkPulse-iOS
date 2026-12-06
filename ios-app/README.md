# 领驭 900（LynkPulse-iOS · iOS 源码工程）

面向领克 900（Flyme Auto 2.5）的 **100% 原生 Swift + SwiftUI 独立 iOS 客户端**。采用**多彩苹果原生视觉体系**，最低支持 **iOS 16.0**，使用 Xcode 27.2 / iOS 27.2 SDK 构建，原生适配标准 iPhone 与 iPhone Duo 折叠屏分栏。当前版本为 **`v1.4.1`（Build 32）**。

> **许可协议**：详见仓库根目录 [LICENSE](../LICENSE) —— **仅限个人学习、研究与自用，严禁任何形式商用**。

## 工程模块一览

| 模块 | 核心文件 | 能力说明 |
| --- | --- | --- |
| **协议与数据核心** | `Core/Sources/LightboxProtocol/` | 零 UI 依赖的纯 Foundation 核心：ADB 帧与 Sync 流式传输、RSA-2048 公钥编码、二维码与 `lightbox://` 深链路由、OTA / 记录仪 `Range` 断点续传 / 应用市场模型、领克 900 车况白名单解析、每日里程增量、自定义字体校验、阈值告警与本地历史归档（含 **44 项单元测试**） |
| **多彩原生设计系统** | `AuroraDesignSystem.swift`<br>`LightboxTrialApp.swift` | 八大功能主题色（`AuroraFeature`）、浅/深双模对比度校准、自适应明亮 Hero 卡（`auroraHeroCard`）、系统设置风分组列表（`AuroraGroupedCard` / `AuroraNavRow`）、快捷磁贴、毛玻璃悬浮胶囊标签栏与大屏多彩侧边栏，默认跟随系统外观 |
| **首页与车辆信息** | `DashboardView.swift`<br>`VehicleInfoView.swift`<br>`VehicleControlClient.swift` | 时段问候语座舱卡、4 枚快捷磁贴、Apple 健身圆环风双能源看板、领克 900 四轮胎压俯视展台、交互式 Swift Charts 长期趋势图（12V 健康 / 电芯压差 / 每日里程 / 累计里程）、明亮风 3x 车况分享海报与自定义提醒阈值 |
| **远程看车与喊话** | `RemoteHubView.swift`<br>`RemoteViewClient.swift`<br>`RemoteViewScreen.swift` | WebRTC 多镜头实时查看（含车内 2 水平防镜像）、360° 俯视选镜台、清晰度记忆、4x 双指缩放/拖动/双击复位、全屏沉浸模式、帧级高清抓拍存相册、远程语音喊话与折叠式行人停留预警 |
| **灯语与创作工作室** | `LightShowView.swift`<br>`LightStudioEngine.swift`<br>`LightStudioView.swift` | 快捷指令风双列灯语库、内置灯效轮播与毛玻璃控灯坞；模块化卡片工作台，支持前 `364×28` / 后 `246×8` 实车 LED 点阵仿真、自定义 `.ttf`/`.otf` 字体（≤10 MB）、字号/速度滑块、GIF 逐帧解码、相册视频裁剪转码与 30 个本地收藏夹 |
| **车机安装、市场与管理** | `ConnectionView.swift`<br>`ADBClient.swift`<br>`DeviceDiscovery.swift`<br>`OfficialOTAClient.swift`<br>`CarMarketView.swift`<br>`CarAppsView.swift` | 三步分色无线 ADB 安装引导、Android 11–15 随机热点网关发现、Keychain RSA-2048 认证、官方包与本地 APK SHA-256 校验推送、App Store 风车机应用市场、`user 12 / 13 / 100` 多屏管理与悬浮窗/无障碍权限体检 |
| **记录仪与系统集成** | `DashcamClient.swift`<br>`DashcamView.swift`<br>`VehicleAppIntents.swift`<br>`QRScannerView.swift`<br>`ToolsView.swift`<br>`DiagnosticsView.swift` | 系统「照片」风记录仪画廊（禁用蜂窝直连、HTTP `Range` 断点续传与批量存相册）；iOS 16+ 原生 Siri & 快捷指令（`AppIntents`）；三合一扫码、APK 指纹校验、RSA 密钥管理与实时运行日志 |

## 本地构建与测试（macOS）

```sh
# 运行 44 项协议核心单元测试
swift test --package-path ios-app/Core

# 编译 iOS 模拟器版本
xcodebuild -project ios-app/LightboxTrial.xcodeproj -scheme LightboxTrial \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```
