<div align="center">

<img src="ios-app/LynkPulse/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="96" height="96" alt="领驭 900 App Icon" style="border-radius: 22px;" />

# 领驭 900（LynkPulse-iOS）

**面向领克 900（Flyme Auto 2.5）的 100% 原生 Swift + SwiftUI 独立 iOS 车机互联客户端**

`v2.0.0 (Build 34)` · `iOS 16.0+` · `暖沙流金座舱视觉` · `iPhone & iPhone Duo 折叠屏适配` · `个人学习与自用 · 禁止商用`

</div>

---

**领驭 900（LynkPulse）** 是一款从零使用原生 **Swift / SwiftUI / Swift Charts / AppIntents / WebRTC / Network.framework** 独立构建的 iOS 车机互联应用。工程采用**协议核心与 UI 完全解耦**的双层架构，既可稳定联动领克 900 车机生态，也便于持续演进与自研扩展。

> **许可声明**：本项目采用 **[非商业个人许可协议（LICENSE）](LICENSE)**，仅限个人免费学习、研究、编译与自用，**严禁任何形式的商业销售、付费下载、收费软件源或代签倒卖**。

---

## 设计语言：暖沙流金座舱视觉 & 五维空间架构

应用采用「暖沙流金」座舱轻奢设计体系，支持 **白天（明亮清晰） / 黑夜（深色沉浸） / 跟随系统** 外观场景，并提供 **领克 900 车辆线图 5 种原厂车漆色定制**（经典橙 / 极夜黑 / 云晞灰 / 晨晖蓝 / 拂晓白）；iPhone 端采用清爽的 5 Tab 布局，iPhone Duo 展开屏与 iPad 自动切换左侧分栏工作台：

| 一级空间 | 核心能力 |
| --- | --- |
| **首页** | 车辆在线状态卡（含自定义颜色侧视线稿、剩余电量 / 综合续航 / 车内温度）、快捷控制双卡（远程查看 / 车机软件）与更多能力宫格 |
| **车辆** | 今日能量双圆环（电量 / 油量 + 综合续航 + 纯电/燃油条）、12V / 车内温度 / 总里程、俯视线稿四轮胎压与空气悬架、`总览 / 底盘 / 动力 / 能耗 / 健康 / 壁纸` 六维分类与 90 天趋势图 |
| **互联** | `手机 — 安全服务 — 车辆` 三节点连接链路、车外实况、10 项灯语场景控制、寻车播报，以及行车记录仪、4 步车机安装、动态壁纸、灯语创作与应用市场 |
| **反馈** | 问题反馈与建议（支持选模块 + 最多 3 张截图上传）与官方公告动态 |
| **我的** | 诊断日志导出、车辆绑定管理、领克 900 线图 5 色定制、远程查看默认清晰度（流畅 / 高清 / 超清）、外观场景切换与车机工具箱 |

---

## 核心功能

### 1. 智慧座舱首页与六维车辆状态看板
- **车辆空间首页**：暖沙金边主卡直观呈现车辆在线状态、自定义颜色领克 900 侧视线稿与电量 / 综合续航 / 车内温度；支持右上角一键扫一扫（自动识别绑定码、记录仪码、灯语接收码与壁纸上传码）。
- **今日能量双环与俯视胎压**：暖金电量环 + 居中综合续航 + 森绿油量环 + 纯电/燃油拆分条；俯视线稿环绕四轮独立胎压/胎温卡片与空气悬架状态。
- **六维分类与 90 天本地趋势**：按 `总览 / 底盘 / 动力 / 能耗 / 健康 / 壁纸` 清晰呈现含 BMS 单体压差、充放电功率上限等全部指标；基于 Swift Charts 绘制本地趋势图，支持一键导出 3x 高清分享海报与自定义提醒阈值。

### 2. 远程看车、语音喊话与驻车哨兵（WebRTC）
- **360° 俯视选镜与 4x 缩放抓拍**：支持前视 / 后视 / 左侧 / 右侧 / 车内 1 / 车内 2（自动处理车内 2 水平防镜像）、流畅/高清/超清默认规格记忆、横竖屏全屏沉浸、4 倍双指缩放拖动与帧级高清抓拍存相册。
- **远程语音喊话与行人停留预警**：支持实时双向喊话与车内音静音切换，退出页面或切后台自动释放音频会话；内嵌行人停留预警配置面板。

### 3. 10 项灯语场景配置与灯语创作工作室（LightStudio）
- **全部 10 项灯语场景**：完整解析 `lights.status`（支持前屏/后屏独立显示 `frontLabel` / `rearLabel` 与嵌套 `gaze` 对象），覆盖 **随速/基础、双闪、转向、智驾、驻车、AUTO HOLD、注视、行车、倒车、紧急**。
  - **24 项内置白名单与前后屏选择**：7 项内置场景严格按车机白名单选配并支持 `前后屏同步 / 仅前屏 / 仅后屏`；
  - **注视灯语独立配置**：支持 `P 挡` 与 `AUTO HOLD` 独立开关及样式选择；
  - **安全场景与行车校验**：倒车/紧急场景自动走车机灯语库播放（`lights.library.play`），清除配置自带 `confirm: true` 二次确认，并针对行驶中车速校验错误（`VEHICLE_NOT_PARKED` / `VEHICLE_STATE_UNKNOWN`）提供专门的安全提示。
- **1:1 实车像素创作**：仿真领克 900 前灯 `364×28` 与后灯双段 `246×8`，支持自定义字体（`.ttf` / `.otf`）、GIF 动图、视频转码与热点扫码直传车机。

### 4. 动态壁纸（云端状态 + 局域网扫码传 MP4）
- **壁纸状态查询**：通过安全控制通道查询车机当前壁纸名称、类型、服务启用、运行状态与授权状态。
- **局域网扫码传自定义 MP4**：连接车机热点后，扫描车机「扫码上传视频」二维码即可直接在 App 内置 Safari 视图中挑选 iPhone 相册或文件中的 MP4 直传车机，无需离开应用。

### 5. 4 步车机无线安装、应用市场与行车记录仪
- **4 步无线安装引导**：原生 Swift ADB TCP + iOS Keychain RSA-2048 认证，为 **LIGHTBOX MAX**、**后排吸顶屏（支持一键读取后屏版本）** 与 **壁纸组件** 提供 `1 连接车机 → 2 下载文件 → 3 校验文件 → 4 车机安装` 全程进度指引，同时内置第三方 APK 推送、应用市场与多屏应用管理。
- **行车记录仪热点直连画廊**：扫码直连车机录像（不经云端），支持在线预览、**HTTP `Range` 断点续传**与多选批量保存到相册。
- **苹果原生生态**：内置 iOS 16+ `AppIntents`（Siri / 快捷指令免 Extension 兼容全能签）、`lightbox://` 深链与 iPhone Duo 折叠屏自适应。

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

1. 前往 **[GitHub Releases](https://github.com/qunquanrui-coder/LynkPulse-iOS/releases)** 下载最新版 `LynkPulse-unsigned.ipa`（附 `.sha256` 校验文件）。
2. 无付费证书可使用免费 Apple ID 搭配 **SideStore + 本地回环 VPN + 快捷指令** 实现 7 天自动续签，详见 **[iOS 免费自签名与自动续签指南](docs/ios-sideload-guide.md)**。

---

## 项目结构与本地构建

```text
LynkPulse-iOS/
├── ios-app/
│   ├── Core/                  # SwiftPM 纯 Foundation 协议与数据分析核心（44 项单元测试）
│   ├── LynkPulse/         # SwiftUI 客户端源码与多彩原生设计系统
│   ├── LynkPulse.xcodeproj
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
xcodebuild -project ios-app/LynkPulse.xcodeproj -scheme LynkPulse \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

---

## 开源许可与合规边界

- 本项目遵循根目录 **[LICENSE](LICENSE)**（非商业个人许可协议）：允许个人免费学习、研究、编译与自用；未经书面许可，严禁任何形式的商业销售、付费分发、收费软件源、付费代签名或闭源商用。
- 本客户端仅作为个人车机互联工具使用，不绕过任何车机授权校验或行车安全限制；实车使用请严格遵守交通法规与安全提示，风险由使用者自行承担。
