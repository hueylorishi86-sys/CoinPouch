<div align="center">
  <img src="docs/images/app_icon.png" alt="小钱兜 CoinPouch Icon" width="112" height="112" />
  <h1>小钱兜 · CoinPouch</h1>
  <p><strong>100% 离线优先的个人记账、存钱罐、账单导入、订阅雷达与报销借还助手</strong></p>
  <p><em>Offline-first personal bookkeeping, piggy banks, bill import, subscription radar &amp; reimbursement ledger.</em></p>

  <p>
    <a href="https://github.com/hueylorishi86-sys/CoinPouch/releases/latest">
      <img src="https://img.shields.io/badge/Release-v1.1.0-0A84FF?style=flat-square&logo=github" alt="Release v1.1.0" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.x" />
    <img src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android API 24+" />
    <img src="https://img.shields.io/badge/Database-SQLCipher%20v4-2E7D32?style=flat-square" alt="SQLCipher v4" />
    <img src="https://img.shields.io/badge/Network%20Permission-ZERO-1565C0?style=flat-square" alt="Zero Network Permissions" />
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="MIT License" />
    </a>
  </p>

  <p>
    <a href="#界面预览--screenshots">界面预览</a> ·
    <a href="#为什么选择小钱兜--why-coinpouch">核心亮点</a> ·
    <a href="#核心功能详解--key-features">功能详解</a> ·
    <a href="#隐私与工程保障--privacy--engineering-guarantees">隐私与工程</a> ·
    <a href="#下载与安装--download--install">下载安装</a> ·
    <a href="#技术架构与目录结构--tech-stack--project-structure">技术架构</a> ·
    <a href="#从源码构建--build-from-source">源码构建</a> ·
    <a href="#开源致谢与许可协议--attributions--license">开源致谢</a>
  </p>
</div>

---

## 界面预览 / Screenshots

> 以下均为浅色 / 深色（Light / Dark）双模并排实拍预览，完整呈现基于 Impeller GLSL 着色器的磨砂液态玻璃视觉体系。

<div align="center">

### 记账主页 · 随心记 · 存钱罐 · 月度总览
<img src="docs/screenshots/01_ledger_light_dark.jpg" alt="记账主页浅色与深色双模预览" width="88%" />
<p><sub><strong>记账主页 · 随心记 · 存钱罐 · 月度总览（浅色 / 深色双模）</strong><br />
Ledger Home · Quick Entry · Piggy Bank · Monthly Summary (Light / Dark)</sub></p>

<br />

### 独立 21 大类记账计算器 · 垫付同步报销
<img src="docs/screenshots/02_calculator_light_dark.jpg" alt="独立记账计算器浅色与深色双模预览" width="88%" />
<p><sub><strong>独立 21 大类记账计算器 · 垫付同步报销（浅色 / 深色双模）</strong><br />
21-Category Standalone Calculator · Sync to Reimbursement (Light / Dark)</sub></p>

<br />

### 全局财务总览 · 报销借还聚合 · 未来 30 天订阅预警
<img src="docs/screenshots/03_overview_light_dark.jpg" alt="全局财务总览浅色与深色双模预览" width="88%" />
<p><sub><strong>全局财务总览 · 报销借还聚合 · 未来 30 天订阅预警（浅色 / 深色双模）</strong><br />
Global Overview · Reimbursements &amp; IOUs · 30-Day Subscription Radar (Light / Dark)</sub></p>

</div>

---

## 为什么选择小钱兜 / Why CoinPouch?

| 维度 | 小钱兜 / CoinPouch | 常见云端记账应用 |
| :--- | :--- | :--- |
| **零网络权限与本地加密** | 合并后 APK 零 `INTERNET` / `ACCESS_NETWORK_STATE` / `USE_EXACT_ALARM` 权限；Drift + SQLCipher v4 (`coinpouch_v1.db`) 本地加密，`allowBackup="false"` | 强依赖账号与云端同步，账务明文托管于第三方服务器 |
| **零广告零导流** | 零广告 SDK、零行为埋点、零理财/借贷导流 | 普遍内置开屏广告、信息流与金融产品推广 |
| **零浮点整数金额** | 数据库、领域层与导出全链路采用 `amountMinor` 整数与 `BigInt` 定点汇率 | 易用 `double` / 浮点计算导致分角舍入偏差 |
| **离线语音 + 离线 OCR** | 端侧 `sherpa-onnx` 流式中文语音记账 + Google ML Kit 中文/拉丁离线识别 | 依赖云端语音或云端 OCR 接口，需上传隐私账单与发票 |
| **多平台账单导入** | 原生支持微信、支付宝（UTF-8 / GBK）、主流银行 CSV / XLSX / 多页 PDF 与指纹去重 | 多需手动整理模板，历史回单或 PDF 解析能力受限 |
| **磨砂液态玻璃浅/深双色主题** | Impeller GLSL 实时 13-tap 磨砂玻璃与 Fresnel 高光，双模通透一致且零闪黑 | 多为纯色扁平卡片或静态半透明遮罩 |

---

## 核心功能详解 / Key Features

### 1. 随心记与离线流式中文语音记账
- 内置端侧 `sherpa-onnx` 离线流式中文语音识别，无需联网即可实时转写口述账单（如「午饭 25」「咖啡 18.5」）。
- 6 大常用账户（微信 / 支付宝 / 银行卡 / 信用卡 / 现金 / 其他）一键直选，智能关键词自动归类。
- 独立 **21 大类**收支计算器弹层，支持加减表达式运算、备注、币种切换、`再记一笔` 连记与「公司垫付 · 同步报销」联动开关。

### 2. 存钱罐与多币种资产汇总
- 支持创建多个独立存钱目标，随时查看存钱进度与累计总额。
- 导入账单时可自动识别支付宝小荷包、银行攒钱类流水并归集，同时支持手动存入与取出。
- 多币种存钱罐与跨币种记录基于 ISO 4217 币种代码和 `BigInt` 定点整数汇率精确汇总，告别浮点误差。

### 3. 多维度分析与趣味洞察
- **明细折叠时间线**：按本地日期清晰聚合收支流水，支持快速筛选与展开查阅。
- **双色流水日历**：一屏纵览每日收支起伏，直观回溯消费节奏。
- **直角平切无隙圆环图与内联下钻**：高可读度分类占比分布，点击扇区即可就地展开明细。
- **月度目标 & 月度小票**：由「护财战果盾」升级为按月自动重置的**月度目标**（支持自定义目标配置），并汇总省下的订阅、已到账报销等成果，生成可回顾的月度消费小票。

### 4. 一键导入多平台账单
- 全面覆盖 **微信支付**、**支付宝（UTF-8 & GBK 编码）**、**工商银行 / 成都银行等借记卡与信用卡**，以及**通用英文银行账单**。
- 支持 **CSV / XLSX / 多页 PDF** 智能解析；遇到非标准格式时提供**手动列映射**兜底。
- 内置账单**指纹去重**机制，重复导入同一周期账单不会产生脏数据。

### 5. 订阅续费雷达
- 集中管理视频会员、云服务、软件工具等周期性订阅，在总览展示未来 30 天即将扣款汇总。
- 基于本地闹钟权限 `SCHEDULE_EXACT_ALARM` 发送续费提醒（不声明 `USE_EXACT_ALARM`），提供专属续费日历视图。
- 订阅扣费与日常记账自动联动，清晰展示固定订阅在当月支出中的占比。

### 6. 往来账（报销借还）与端侧 OCR 报销包
- **独立口径 + 谁欠谁汇总**：用户界面统一升级为**「往来账」**，报销、借出与待还不计入个人日常净支出，同时在总览卡片清晰聚合谁欠谁汇总与待收/待还分项。
- **到期日徽章、3 步快捷操作与本地催还文案**：内置到期日提醒徽章、快捷分次结清与实时改额（按 `remainingAmount` / `settledAmount` 精确统计），以及纯离线本地催还文案生成器。
- **端侧离线 OCR 与一键导出**：集成 Google ML Kit 中文 / 拉丁离线文字识别，支持从**系统分享面板直接导入票据**，并在本地一键打包生成可打印 **PDF** 与 **Excel** 报销包。

### 7. 明文 CSV 全量导出与 30 天备份提醒
- **6 张 UTF-8 BOM RFC 4180 CSV**：除 `LGBK` v2 加密备份外，支持一键导出 6 份标准 UTF-8 BOM 明文 CSV（Excel 直开不乱码），采用 `.tmp` 原子写入重命名机制并在导出前展示明文安全提示。
- **30 天加密备份提醒**：内置 30 天加密备份周期提醒，支持 7 天稍后提醒（Snooze），兼顾数据便携性与备份习惯。

### 8. 液态玻璃 UI 三件套与柔和动效
- **克制的 `liquid_glass_widgets` + Impeller GLSL**：融合 `liquid_glass_widgets`（顶栏、底部导航 Dock 与首页 3 张核心卡片，支持手动开关及 `<50fps` 自动降级）与自研 `shaders/liquid_glass.frag` 13-tap 真实 GPU 磨砂模糊和 Fresnel 边缘高光。
- **`lucide_icons_flutter` 与品牌徽章**：全局线性图标采用 Lucide 图标体系（字体 tree-shake 精简 98.5%）并配以微信/支付宝专属品牌徽章。
- **iOS 弹簧按压与 Cupertino 转场**：结合全局 `BouncingScrollPhysics` 阻尼回弹、iOS 弹簧按压微交互与 Cupertino 页面转场，配合等宽数字（`FontFeature.tabularFigures()`）保持金额列严丝合缝。

> **English Summary**
> - **Quick Entry & Offline Mandarin Voice**: On-device `sherpa-onnx` streaming ASR, 6 one-tap accounts, auto-categorization, and a 21-category standalone calculator with direct reimbursement sync.
> - **Multi-Currency Piggy Banks**: Auto-detects Alipay/bank savings entries, supports manual deposits/withdrawals, and aggregates balances using fixed-point `BigInt` exchange rates.
> - **Insights & Monthly Goals**: Collapsible timeline ledger, dual-tone cashflow calendar, seamless flat-cut donut chart with inline drill-down, customizable monthly-resetting goals, and monthly receipt view.
> - **Smart Multi-Platform Bill Import**: Parses WeChat Pay, Alipay (UTF-8 & GBK), major bank debit/credit statements (ICBC, Bank of Chengdu, etc.), and generic English statements (CSV / XLSX / multi-page PDF) with manual column mapping and fingerprint deduplication.
> - **Subscription Renewal Radar**: Recurring cycle tracking, local alarm notifications (`SCHEDULE_EXACT_ALARM`, no `USE_EXACT_ALARM`), renewal calendar, and automatic linkage to daily bookkeeping.
> - **Balances (Reimbursements & IOUs) & Offline OCR Packs**: Excluded from daily spending yet aggregated with who-owes-whom summaries, due-date badges, 3-step quick actions, offline reminder text generator, partial settlements, Google ML Kit offline OCR, and PDF / Excel export.
> - **Plaintext CSV Export & 30-Day Backup Reminder**: Atomic UTF-8 BOM RFC 4180 export across 6 CSV tables with risk confirmation, plus a 30-day encrypted backup reminder (7-day snooze).
> - **Liquid Glass UI Trio**: Restrained `liquid_glass_widgets` (with toggle & `<50fps` auto-degrade) + Impeller GLSL shader, `lucide_icons_flutter` + WeChat/Alipay brand badges, and iOS spring press & Cupertino transitions.

---

## 隐私与工程保障 / Privacy & Engineering Guarantees

- **零网络权限（可自检验证）**：合并后 APK 不声明 `INTERNET`、`ACCESS_NETWORK_STATE` 或 `USE_EXACT_ALARM` 权限，可用 `aapt2 dump permissions CoinPouch-v1.1.0-arm64-v8a.apk` 亲自核验。
- **SQLCipher v4 本地加密与运行时自检**：数据库命名为 `coinpouch_v1.db`（启动时自动从旧名 `leakguard_v1.db` 无损重命名迁移），打开时通过 `PRAGMA cipher_version;` 执行 SQLCipher 运行时自检；主密钥由 `flutter_secure_storage` 安全托管。
- **加密备份 `LGBK` v2 与原子恢复**：导出采用 `LGBK` v2 格式（AES-256-GCM + 600,000 次 PBKDF2 迭代，向后兼容 v1）；恢复前自动创建快照并执行原子保险库切换，降低中断损坏风险。
- **附件保险库 `CPVF` v1**：票据附件采用逐文件 AES-256-GCM 加密（`CPVF` v1），绑定文件路径作为 AAD，防止密文被跨路径置换。
- **应用锁与防爆破退避**：支持生物识别解锁及 PIN / 8–64 位混合口令（600,000 次 PBKDF2 派生），并内置持久化指数退避锁定机制。
- **禁用系统云端备份**：Android 清单显式声明 `android:allowBackup="false"` 与 `android:fullBackupContent="false"`。
- **金额零浮点误差**：全链路禁用 `double` 存储货币金额，一律使用最小货币单位整数 `amountMinor`（配合 ISO 4217 币种代码与 `BigInt` 定点汇率），并在展示层启用 `FontFeature.tabularFigures()`。
- **本地时区日期口径**：月度汇总、流水日历与近 7 日趋势均基于设备本地日期提取，避免跨 UTC 边界在凌晨时段出现日期倒退。
- **中英双语国际化**：所有界面文案集中维护于 `l10n/` ARB 资源文件（`app_zh.arb` / `app_en.arb`）。

---

## 下载与安装 / Download & Install

前往 GitHub Releases 获取最新 Android 安装包（`arm64-v8a`）：

- **最新版本直达**：[CoinPouch Releases · Latest](https://github.com/hueylorishi86-sys/CoinPouch/releases/latest)
- **全部历史版本**：[All Releases](https://github.com/hueylorishi86-sys/CoinPouch/releases)
- **安装包文件名**：`CoinPouch-v1.1.0-arm64-v8a.apk`（`101.42 MB`，正式 RSA-4096 Release 签名 `CN=CoinPouch`）
- **iOS 真机自测构建**：当前暂不提供 App Store / TestFlight 分发，需在 macOS + Xcode 环境下自行签名安装，详见 [`docs/IOS_SELF_TEST_GUIDE.md`](docs/IOS_SELF_TEST_GUIDE.md)。

### 安装包体积构成 / APK Size Breakdown

本安装包仅包含 `arm64-v8a` 架构，体积约 **101.42 MB**（106,346,872 bytes），主要用于实现 100% 离线 AI 识别与加密存储：

- 离线流式中文语音模型 `model.int8.onnx`（25.12 MB）+ `libsherpa-onnx-jni.so`（25.30 MB）≈ **50.4 MB**（注：按完整语音引擎与模型资源计，含解包/运行资源占用约 67 MB 量级）
- `libapp.so`（Dart AOT，13.44 MB）+ `libflutter.so`（10.82 MB）
- Google ML Kit 离线 OCR 引擎 `libmlkit_google_ocr_pipeline.so`（10.55 MB）及识别模型
- 内置离线中文字体 `NotoSansSC-Regular.ttf`（压缩后 6.00 MB / 原始 10.05 MB）
- `libsqlcipher4.so`（4.64 MB）

### 权限与 SHA-256 自检 / Integrity & Permissions Verification

```powershell
# Windows PowerShell 校验 SHA-256
Get-FileHash .\CoinPouch-v1.1.0-arm64-v8a.apk -Algorithm SHA256
```

```bash
# Linux / macOS 校验 SHA-256
sha256sum -c SHA256SUMS.txt

# 使用 aapt2 校验零网络权限（应无 INTERNET / ACCESS_NETWORK_STATE / USE_EXACT_ALARM）
aapt2 dump permissions CoinPouch-v1.1.0-arm64-v8a.apk
```

### 从旧版 debug 签名 `com.leakguard.app` 迁移 / Migrating from Legacy `com.leakguard.app`

> **重要提示**：`v1.0.0` 为首个公开正式基线版本，Android 包名已统一为 `com.hueylorishi.coinpouch` 并使用正式 RSA-4096 密钥签名（`CN=CoinPouch`）。因此**无法通过 `adb install -r` 直接覆盖安装**旧版 debug 签名的 `com.leakguard.app`（二者可并存）。
>
> 迁移步骤：
> 1. 打开旧版应用（`com.leakguard.app`），在「设置 → 备份与恢复」中导出加密备份文件（`.lgbk`）。
> 2. 安装新版 `CoinPouch-v1.1.0-arm64-v8a.apk`（包名 `com.hueylorishi.coinpouch`）。
> 3. 打开新版小钱兜，在「设置 → 备份与恢复」中导入刚才导出的备份文件（完全兼容 `LGBK` v1 与 v2 格式），核对账本与附件无误后再自行决定是否卸载旧版。

---

## 技术架构与目录结构 / Tech Stack & Project Structure

| 分层 / 领域 | 核心技术 / 依赖 |
| :--- | :--- |
| **UI 框架与图形** | Flutter `3.x` · Impeller GLSL (`shaders/liquid_glass.frag`) · Inter / Noto Sans SC |
| **状态管理与路由** | `flutter_riverpod` · `go_router` |
| **本地加密存储** | `drift` · `sqlite3` (SQLCipher v4, `coinpouch_v1.db`) · `flutter_secure_storage` |
| **端侧智能识别** | `k2-fsa/sherpa-onnx`（离线流式中文 ASR）· `google_mlkit_text_recognition`（离线 OCR） |
| **导出与账单解析** | `pdf` · `printing` · `excel` · `charset`（UTF-8 / GBK）· `share_plus` |
| **安全与系统能力** | `local_auth` · `cryptography`（AES-256-GCM / PBKDF2）· `flutter_local_notifications` · `timezone` |
| **国际化** | `flutter_localizations` · `intl` · `l10n/` 双语 ARB |

```text
CoinPouch/
├── lib/                 # 应用核心源码（全面统一 CoinPouch* 命名）
│   ├── app/             # 路由、主题、设计令牌与液态玻璃基础组件
│   ├── core/            # 数据库、加密备份/附件保险库、金额/汇率、日期与工具层
│   ├── features/        # 记账、存钱罐、账单导入、订阅雷达、报销借还、总览与设置
│   └── main.dart        # 应用入口
├── shaders/             # Impeller GLSL 着色器（liquid_glass.frag）
├── l10n/                # 中英双语 ARB 文案资源（app_zh.arb / app_en.arb）
├── assets/              # 内置字体（Inter / Noto Sans SC）与静态图片资源
├── android/             # Android 工程配置（包名 com.hueylorishi.coinpouch）
├── ios/                 # iOS 工程目录（IPHONEOS_DEPLOYMENT_TARGET=15.5）
├── docs/                # 文档与截图（含 docs/IOS_SELF_TEST_GUIDE.md）
└── test/                # 单元测试与 Widget 测试套件（620 项用例）
```

---

## 从源码构建 / Build from Source

### 环境要求 / Prerequisites

- Flutter `3.x`（推荐 `stable` 通道；Dart SDK `^3.14.4`）
- Android SDK（`compileSdk 36` / `minSdk 24` / `targetSdk 35`）
- JDK `17`

### 构建与验证命令 / Commands

```bash
# 1. 拉取依赖
flutter pub get

# 2. 静态代码分析
flutter analyze --no-pub

# 3. 运行单元测试与 Widget 测试
flutter test --no-pub -j 1

# 4. 构建 arm64-v8a Release APK
flutter build apk --release --split-per-abi --target-platform android-arm64 --no-pub
```

> **签名配置提醒**
> - Android 包名为 `com.hueylorishi.coinpouch`（`namespace` 与 Kotlin 包名已全面统一，`MethodChannel`/`EventChannel` 前缀为 `com.hueylorishi.coinpouch/`）。
> - 公开发布使用仓库外保管的正式 RSA-4096 Keystore（通过本地 `android/key.properties` 注入）。仓库不包含任何签名密钥；自行构建 Release 包请配置你自己的 `android/key.properties`，切勿将 `*.jks`、`*.keystore` 或 `key.properties` 提交至版本库。

---

## 问题反馈与安全声明 / Feedback & Security

- **Bug 反馈与功能建议**：请前往 [GitHub Issues](https://github.com/hueylorishi86-sys/CoinPouch/issues) 提交复现步骤与环境信息（上传截图前请先脱敏真实金额与个人隐私）。
- **安全漏洞报告**：请勿提交公开 Issue，详见 [SECURITY.md](SECURITY.md) 中的私密反馈指引。
- **版本更新记录**：查看完整版本变更请访问 [CHANGELOG.md](CHANGELOG.md)。

---

## 开源致谢与许可协议 / Attributions & License

感谢以下优秀的开源项目与组件：

- **[k2-fsa/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)** (Apache-2.0) — 端侧离线流式中文语音识别引擎
- **[Flutter](https://flutter.dev/)** — 跨平台 UI 与 Impeller 渲染引擎
- **[Riverpod](https://riverpod.dev/)** & **[GoRouter](https://pub.dev/packages/go_router)** — 状态管理与声明式路由
- **[Drift](https://drift.simonbinder.eu/)** & **[SQLCipher](https://www.zetetic.net/sqlcipher/)** — 本地加密关系型数据库
- **[Google ML Kit](https://developers.google.com/ml-kit)** — 端侧离线文字识别（中文与拉丁文）
- **[Inter](https://rsms.me/inter/)** & **[Noto Sans SC](https://fonts.google.com/noto/specimen/Noto+Sans+SC)** — SIL Open Font License 开源字体（许可文件见 `assets/fonts/`）

本项目基于 [MIT License](LICENSE) 开源。
