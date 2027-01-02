# 小钱兜（CoinPouch）iOS 个人自测安装指南

> 适用场景：**零付费开发者账号、不上架 App Store、不走 TestFlight**，仅使用个人免费 Apple ID 将小钱兜安装到自己的 iPhone 上长期自用与测试。

---

## 1. 前置准备与账号要求

开始前请确认已准备好以下环境：

- **Apple ID**：任意免费个人 Apple ID（无需购买 $99/年 Apple Developer Program）。
- **iPhone 真机**：系统版本 **iOS 15.5 或更高**（`google_mlkit_text_recognition` 与 `project.pbxproj` 最低部署目标均为 `15.5`）。
- **Mac 电脑**（方案一必需；方案二构建未签名 `.ipa` 时同样需要 macOS 或云端 macOS Runner）：
  - macOS + **Xcode 15+**（含最新 iOS SDK 与 Command Line Tools：`xcode-select --install`）
  - **Flutter 3.x**（与本项目 `pubspec.yaml` 版本一致，可通过 `flutter doctor` 检查）
  - **CocoaPods**：`brew install cocoapods`（或 `sudo gem install cocoapods`）
- **数据线**：使用可传输数据的 USB-C / Lightning 线连接 Mac 与 iPhone（首次连接请在 iPhone 上点击「信任此电脑」）。
- **开启 iPhone 开发者模式（iOS 16+ 必需）**：
  1. 连接 Xcode 或安装开发者应用后，前往 iPhone **设置 → 隐私与安全性 → 开发者模式**。
  2. 打开开关，按提示重启手机并输入锁屏密码确认开启。

---

## 2. 方案一：Mac + Xcode 免费 Apple ID 直装（推荐）

这是最直接、排错最方便的个人自测方式。

### 步骤 1：拉取依赖与安装 CocoaPods

在 Mac 终端进入项目根目录执行：

```bash
flutter pub get
cd ios && pod install
cd ..
```

> 若遇到 CocoaPods 索引过旧导致拉取失败，可运行 `cd ios && pod repo update && pod install`。

### 步骤 2：在 Xcode 中配置个人免费签名

1. 打开 Workspace（**注意打开 `.xcworkspace`，不要打开 `.xcodeproj`**）：
   ```bash
   open ios/Runner.xcworkspace
   ```
2. 在左侧项目导航栏点击根节点 **`Runner`** → 中间区域选择 TARGETS 下的 **`Runner`** → 切换到 **`Signing & Capabilities`** 标签页。
3. 勾选 **`Automatically manage signing`**。
4. 在 **`Team`** 下拉菜单中选择你的免费个人账号（显示为 `Your Name (Personal Team)`；若未登录，先在 Xcode 顶部菜单 `Xcode → Settings → Accounts` 中添加 Apple ID）。
5. **Bundle Identifier 处理**：
   - 默认值：`com.hueylorishi.coinpouch`。
   - 如果 Xcode 提示 `Failed to register bundle identifier`（说明该 Bundle ID 已被其他团队占用），将其临时改为你个人唯一的 ID（例如 `com.yourname.coinpouch.dev`）。
   - **重要**：之后每次续签都请保持同一个个人 Bundle ID，以便系统原地覆盖安装、保留本地加密数据库。

### 步骤 3：编译并安装到 iPhone

在项目根目录终端运行（或直接在 Xcode 顶部选择你的 iPhone 后按 `Cmd + R`）：

```bash
# 查看已连接的真机 Device ID
flutter devices

# 以 Release 模式安装（离线脱离电脑后也可直接打开运行，且性能与液态玻璃效果最佳）
flutter run --release -d <你的iPhone设备ID>
```

> **提示**：请优先使用 `--release` 构建安装。Debug 模式在断开 Xcode 后可能会因 JIT 限制无法在手机上独立启动。

### 步骤 4：在 iPhone 上信任开发者证书

首次安装完成后，点击桌面图标可能提示「未受信任的开发者」：

1. 打开 iPhone **设置 → 通用 → VPN 与设备管理**。
2. 在「开发者 App」下找到你的 Apple ID 邮箱。
3. 点击 **信任「你的 Apple ID」** 并确认。
4. 返回桌面即可正常打开小钱兜。

---

## 3. 方案二：AltStore / SideStore 自签侧载（适合无线续签）

如果你希望后续不必每次连数据线打开 Xcode 续签，可以在首次由 Mac 构建未签名 `.ipa` 后，配合 AltStore（需同局域网电脑运行 AltServer）或 SideStore（搭配本地 WireGuard 回路即可手机端独立续签）管理 7 天签名。

### 步骤 1：构建未签名 `.ipa`

在 Mac 上进入项目根目录执行：

```bash
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release --no-codesign
```

将产物打包为标准 `.ipa`：

```bash
mkdir -p build/ios/ipa/Payload
cp -r build/ios/iphoneos/Runner.app build/ios/ipa/Payload/
cd build/ios/ipa && zip -r CoinPouch-unsigned.ipa Payload
```

生成的 `build/ios/ipa/CoinPouch-unsigned.ipa` 即可传输到 iPhone（通过 AirDrop / iCloud Drive / 数据线）。

### 步骤 2：导入 AltStore 或 SideStore 签名安装

1. 在 iPhone 上安装并配置好 **AltStore**（需 Mac/Windows 运行 AltServer）或 **SideStore**。
2. 在 AltStore / SideStore 中切换到 **My Apps** → 点击左上角 **`+`** → 选择 `CoinPouch-unsigned.ipa`。
3. 按提示输入你的免费 Apple ID 完成自签与安装（免费账号同时最多激活 3 个侧载 App，含 AltStore/SideStore 本身）。
4. 若未信任证书，前往 **设置 → 通用 → VPN 与设备管理** 信任你的 Apple ID。
5. 之后每 7 天内打开 AltStore（同局域网）或 SideStore（开启本地回环 VPN）点击 **Refresh** 即可无线续签。

---

## 4. 7 天签名有效期与过期处理（重要！防数据丢失）

免费个人 Apple ID 签名的 Provisioning Profile 有效期为 **7 天**，到期后点击小钱兜图标会闪退或提示「App 不再可用」。

> [!WARNING]
> **切勿卸载（删除）小钱兜！**
> 签名过期不会清除沙箱数据——你的本地 SQLCipher 加密数据库（`coinpouch_v1.db`）、Keychain 密钥与所有票据原件依然完好保留在 iPhone 沙箱内。**一旦手动卸载 App，iOS 会立即永久销毁该沙箱数据。**

### 正确续签方式（无损保留数据）

- **方案一（Xcode）**：重新用数据线连接 Mac，保持**相同的 Apple ID 与相同的 Bundle ID**，再次执行 `flutter run --release` 或在 Xcode 中点击 Run 原地覆盖安装，即可立即恢复并保留全部账本数据。
- **方案二（AltStore / SideStore）**：直接在 App 内点击 **Refresh All** 续签；即使已过 7 天，只要未卸载，直接重新刷新或重新导入同包名 `.ipa` 覆盖即可恢复。

### 额外防丢建议

建议定期在 App 内进入 **设置 → 导出加密备份**（AES-256-GCM 离线加密备份文件），通过系统分享保存到 iCloud Drive / 本地「文件」或电脑端，以防换机、系统重置或误删造成数据丢失。

---

## 5. iOS 功能可用性核对表与暂不可用清单

### 功能可用性核对表

| 功能模块 | iOS 状态 | 实现与说明 |
| --- | --- | --- |
| **本地加密数据库（SQLCipher v4）** | ✅ 支持 | 通过 `sqlite3`（`source: sqlcipher4`）+ iOS Keychain 持久化主密钥，100% 离线本地加密存储。 |
| **加密备份与恢复（AES-256-GCM v2）** | ✅ 支持 | 与 Android 格式完全互通，支持跨端无损导入/导出备份（同时兼容旧版 v1 解密）。 |
| **离线 OCR 票据识别（ML Kit）** | ✅ 支持（真机 iOS 15.5+） | 端侧离线运行，需在 iPhone 真机（arm64）验证；首次构建会由 CocoaPods 拉取 ML Kit 模型框架。 |
| **文件导入与导出分享** | ✅ 支持（App 内） | App 内通过 `file_picker` 导入票据/备份、通过 `share_plus` 导出 PDF/Excel/备份/长图。 |
| **系统外部「分享到小钱兜」（Share Extension）** | ⏸️ 暂不支持 | 当前仅 Android 支持外部应用直接分享进小钱兜；iOS 请先在外部保存图片/文件后于 App 内导入。 |
| **离线流式语音记账（`sherpa-onnx`）** | ⏸️ 暂不可用（已优雅降级） | 原生 `sherpa-onnx` 离线引擎目前仅接入 Android；iOS 原生通道已显式返回不可用信号，界面会优雅降级并引导直接使用 **iOS 系统键盘听写（麦克风键）**，不会报错或崩溃。 |
| **应用锁（Face ID / Touch ID）** | ✅ 支持 | 基于 `local_auth` + `NSFaceIDUsageDescription`，支持面容 ID / 触控 ID 及系统锁屏密码解锁。 |
| **本地订阅与到期通知** | ✅ 支持 | 基于 `UNUserNotificationCenter` 离线触发；iOS 无 Android `USE_EXACT_ALARM` 限制，权限中心自动标记正常。 |
| **液态玻璃视觉与 iOS 弹簧动效** | ✅ 支持 | Impeller GLSL 磨砂液态玻璃着色器与 `BouncingScrollPhysics` 弹性滚动原生适配 iOS。 |
| **权限中心与系统设置跳转** | ✅ 支持 | `AppDelegate.swift` 已实现 `com.hueylorishi.coinpouch/permissions` 原生相机/麦克风/通知权限实时查询、申请与跳转系统设置。 |

### 环境与构建说明（诚实声明）

- 本次 iOS 原生配置（`Info.plist`、`AppDelegate.swift`、`project.pbxproj`）是在 **Windows 开发环境**下完成编写与静态检查的，**尚未在 macOS 环境下执行 `pod install` 与 `xcodebuild` 真机编译实测**。
- 首次在 Mac 上构建时，请按本文「第 2 节」执行 `flutter pub get` → `cd ios && pod install` → Xcode 真机编译，并在真机上重点自测：冷启动数据库初始化、Face ID 应用锁、相机/相册/通知权限弹窗、离线 OCR 扫描及加密备份导出导入。
