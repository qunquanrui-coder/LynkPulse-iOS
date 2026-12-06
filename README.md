<div align="center">

<img src="ios-app/LightboxTrial/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="96" height="96" alt="领驭 900 App Icon" style="border-radius: 22px;" />

# 领驭 900（LynkPulse-iOS）

**面向领克 900（Flyme Auto 2.5）的 100% 原生 Swift + SwiftUI 独立 iOS 车机互联客户端**

`v1.4.1 (Build 32)` · `iOS 16.0+` · `多彩苹果原生视觉` · `iPhone & iPhone Duo 折叠屏适配` · `个人学习与自用 · 禁止商用`

</div>

---

**领驭 900（LynkPulse）** 是一款从零使用原生 **Swift / SwiftUI / Swift Charts / AppIntents / WebRTC / Network.framework** 独立构建的 iOS 车机互联应用。工程采用**协议核心与 UI 完全解耦**的双层架构，既可稳定联动领克 900 车机生态，也便于持续演进与自研扩展。

> **许可声明**：本项目采用 **[非商业个人许可协议（LICENSE）](LICENSE)**，仅限个人免费学习、研究、编译与自用，**严禁任何形式的商业销售、付费下载、收费软件源或代签倒卖**。

---

## 设计语言：多彩苹果原生视觉

应用默认跟随 iOS 系统深浅外观（可在「工具与日志」随时切换 **跟随系统 / 深色模式 / 浅色模式**），融合 Apple「健康 / 健身 / 家庭 / 照片 / App Store」的设计语言，为八大核心模块赋予独立标志色，告别单调与刺眼霓虹：

| 模块 | 功能主题色 | 视觉与交互体验 |
| --- | --- | --- |
| **首页 & 车辆信息** | 活力绿 | 时段问候语明亮座舱卡、4 枚快捷磁贴、健身圆环风双能源仪表与四轮胎压展台 |
| **远程查看 & 喊话** | 暖阳橙 | HomeKit 摄像头风格实时视窗、360° 俯视选镜台与全屏 4x 沉浸缩放 |
| **远程灯语 & 创作** | 洋红紫 | 快捷指令风双列灯语卡、毛玻璃悬浮控灯坞与 1:1 实车 LED 点阵仿真画布 |
| **行车记录仪** | 珊瑚红 | 系统「照片」风按日期分组画廊、多视角色彩标签与毛玻璃悬浮批量保存栏 |
| **车机连接与安装** | 系统蓝 | 三步分色无线安装进度条、网关自动探测与多屏空间选择 |
| **车机应用市场** | 青碧色 | App Store 风格多色分类胶囊、大圆角图标与直链校验下载 |
| **车机应用管理** | 靛蓝色 | 多屏空间体检、套件状态徽章与权限一键修复 |
| **工具与诊断日志** | 岩灰蓝 | 系统「设置」风分组工具箱、三合一扫码识别与本机密钥管理 |

---

## 核心功能

### 1. 智慧座舱首页与车辆信息看板
- **明亮概览首页**：自动按早/中/晚问候，集中展示综合续航、纯电/燃油双色胶囊进度条、电量/油量/车内温度指标块与 OTA 更新提示；支持多车快速切换与下拉刷新。
- **双能源圆环与四轮胎压**：电量绿环 + 居中大字续航 + 油量橙环；高清领克 900 俯视展台实时联动四轮胎压与胎温，按正常（绿）/ 偏离阈值（橙）/ 车机告警（红）高亮提示。
- **油电出行占比 & 90 天本地趋势**：基于 Swift Charts 绘制 **12V 小电瓶健康度**、**高压电芯压差（mV）**、**每日行驶里程** 与 **累计里程**，按住图表左右拖动即可实时读取每日数值，全部数据仅存本机。
- **车况海报 & 自定义提醒阈值**：一键生成 3x 高清明亮风车况分享海报存入相册或分享车友；支持自定义低/高胎压、12V 低电压、低纯电续航与低油量提醒。

### 2. 远程看车、语音喊话与驻车哨兵（WebRTC）
- **360° 俯视选镜与 4x 缩放抓拍**：点击领克 900 俯视图方位即可切换前视 / 后视 / 左侧 / 右侧 / 车内 1 / 车内 2（自动处理车内 2 水平防镜像），支持流畅/高清/超清切换、横竖屏全屏沉浸、4 倍双指缩放拖动与帧级高清抓拍存相册。
- **远程语音喊话**：支持实时双向喊话与车内音静音切换，退出页面或切后台自动断开并安全释放音频会话。
- **行人停留预警**：内嵌折叠式哨兵配置面板，支持锁车触发、高精准目标识别、灵敏度微调、暂停/恢复与停留事件确认。

### 3. 远程灯语与灯语创作工作室（LightStudio）
- **远程控灯**：按动态/静态/实时/爆闪分类浏览车机灯语库，横向切换车机内置灯效与凝视场景，底部悬浮坞支持暂停 / 恢复 / 停止 / 全停 / 寻车播报（播放前由车机独立校验 P 挡安全条件）。
- **1:1 实车像素创作**：实时仿真领克 900 前灯 `364×28` 与后灯双段 `246×8`（含中间车标物理分区，支持左右相同 / 镜像 / 整条），支持实车 LED 点阵网格开关。
- **全格式素材与自定义字体**：支持纯文字动效、静态图片、**GIF 动图逐帧解码**、**相册视频裁剪转 30fps H.264 MP4**；支持前后灯独立导入 `.ttf` / `.otf` 自定义字体（≤ 10 MB）、字号比例与速度滑块，内置场景模板与 **30 个本地收藏方案**，一键导出 `edited-light.zip` 分享或热点扫码直传车机。

### 4. 车机无线 ADB 安装、应用市场与多屏管理
- **三步无线安装引导**：纯原生 Swift 实现 ADB TCP 与 iOS Keychain RSA-2048 认证、Android 11–15 随机热点网关探测、官方 OTA 包 SHA-256 校验缓存与本地 APK 推送，支持中控屏（`user 12`）/ 副驾屏（`user 13`）/ 后排娱乐屏（`user 100`）安装与多空间彻底卸载。
- **车机应用市场**：App Store 风格在线目录，按音乐/影视/浏览器/工具等分类筛选，支持直链 APK 自动校验载入待装区。
- **多屏应用管理与体检**：一键检测车机套件版本、悬浮窗与 HUD 无障碍权限状态，支持第三方应用搜索、清数据与安全卸载。

### 5. 行车记录仪画廊与苹果原生生态
- **热点高速直连画廊**：扫码直连车机记录仪（自动禁用蜂窝回退），支持在线预览、**HTTP `Range` 断点续传**、字节完整性校验及多选批量保存至系统相册。
- **Siri、快捷指令与大屏适配**：内置 iOS 16+ `AppIntents`（免独立 Extension，兼容全能签），支持直接语音查询车况或直达功能页；支持 `lightbox://` 深链、相机/相册/手电筒三合一扫码，以及标准 iPhone 与 iPhone Duo 折叠屏分栏自适应。

---

## 安装与更新

### 方式一：软件源订阅（全能签 / 轻松签 / SideStore / AltStore 推荐）

保持原 Bundle ID（`com.qunquanrui.xuewantrial`）并使用同一签名证书即可直接覆盖升级，完整保留车辆绑定、车况历史、灯语收藏夹与 ADB 密钥：

- **国内直连镜像源（jsDelivr CDN，推荐）**：
  ```text
  https://cdn.jsdelivr.net/gh/qunquanrui-coder/LynkPulse-iOS@main/repo/apps.json
  ```
- **GitHub 实时源**：
  ```text
  https://raw.githubusercontent.com/qunquanrui-coder/LynkPulse-iOS/main/repo/apps.json
  ```

### 方式二：直接下载 IPA & 免费自签名自动续签

1. 前往 **[GitHub Releases](https://github.com/qunquanrui-coder/LynkPulse-iOS/releases)** 下载最新版 `LightboxTrial-unsigned.ipa`（附 `.sha256` 校验文件）。
2. 无付费证书可使用免费 Apple ID 搭配 **SideStore + 本地回环 VPN + 快捷指令** 实现 7 天自动续签，详见 **[iOS 免费自签名与自动续签指南](docs/ios-sideload-guide.md)**。

---

## 项目结构与本地构建

```text
LynkPulse-iOS/
├── ios-app/
│   ├── Core/                  # SwiftPM 纯 Foundation 协议与数据分析核心（44 项单元测试）
│   ├── LightboxTrial/         # SwiftUI 客户端源码与多彩原生设计系统
│   ├── LightboxTrial.xcodeproj
│   └── README.md              # 源码模块说明
├── docs/
│   └── ios-sideload-guide.md  # 免费自签名安装与自动续签教程
├── repo/
│   └── apps.json              # 全能签 / SideStore / AltStore 软件源清单
├── scripts/
│   └── update_repo_json.py    # 订阅源自动更新脚本
└── .github/workflows/         # Xcode 27.2 自动编译、单测与 Release 发布流水线
```

在 macOS（Xcode 16+ / Xcode 27.2）下本地测试与编译：

```sh
# 运行 44 项协议核心单元测试
swift test --package-path ios-app/Core

# 编译 iOS 模拟器版本
xcodebuild -project ios-app/LightboxTrial.xcodeproj -scheme LightboxTrial \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

---

## 开源许可与合规边界

- 本项目遵循根目录 **[LICENSE](LICENSE)**（非商业个人许可协议）：允许个人免费学习、研究、编译与自用；未经书面许可，严禁任何形式的商业销售、付费分发、收费软件源、付费代签名或闭源商用。
- 本客户端仅作为个人车机互联工具使用，不绕过任何车机授权校验或行车安全限制；实车使用请严格遵守交通法规与安全提示，风险由使用者自行承担。
