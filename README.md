<div align="center">
  <img src="docs/images/app_icon.png" alt="小钱兜 CoinPouch Icon" width="112" height="112" />
  <h1>小钱兜 · CoinPouch</h1>
  <p><strong>100% 离线优先的个人记账、存钱罐、账单导入、订阅雷达与报销借还助手</strong></p>
  <p><em>Offline-first personal bookkeeping, piggy banks, bill import, subscription radar &amp; reimbursement ledger.</em></p>

  <p>
    <a href="https://github.com/hueylorishi86-sys/CoinPouch/releases/latest">
      <img src="https://img.shields.io/badge/Release-v3.2.2-0A84FF?style=flat-square&logo=github" alt="Release v3.2.2" />
    </a>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.x" />
    <img src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android API 24+" />
    <img src="https://img.shields.io/badge/Database-SQLCipher%20v4-2E7D32?style=flat-square" alt="SQLCipher v4" />
    <img src="https://img.shields.io/badge/Privacy-Offline--First-1565C0?style=flat-square" alt="Offline-First" />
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
| **离线优先与本地加密** | 100% 离线可用；Drift + SQLCipher v4 本地加密数据库，`allowBackup="false"` | 强依赖账号与云端同步，账务明文托管于第三方服务器 |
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
- **护财战果盾 & 月度小票**：汇总省下的订阅、已到账报销等护财成果，生成可回顾的月度消费小票。

### 4. 一键导入多平台账单
- 全面覆盖 **微信支付**、**支付宝（UTF-8 & GBK 编码）**、**工商银行 / 成都银行等借记卡与信用卡**，以及**通用英文银行账单**。
- 支持 **CSV / XLSX / 多页 PDF** 智能解析；遇到非标准格式时提供**手动列映射**兜底。
- 内置账单**指纹去重**机制，重复导入同一周期账单不会产生脏数据。

### 5. 订阅续费雷达
- 集中管理视频会员、云服务、软件工具等周期性订阅，在总览展示未来 30 天即将扣款汇总。
- 基于本地精确闹钟发送续费提醒，提供专属续费日历视图。
- 订阅扣费与日常记账自动联动，清晰展示固定订阅在当月支出中的占比。

### 6. 报销借还与端侧 OCR 报销包
- **独立口径 + 全局聚合**：报销、借出与待还不计入个人日常净支出，避免扭曲消费统计，同时在总览卡片清晰聚合待收合计与分项。
- **分次结清与实时改额**：支持多次部分还款 / 收款、随时调整金额，自动按 `remainingAmount` 汇总未结清余额，按 `settledAmount` 计入已到账与护财战果盾。
- **端侧离线 OCR 与一键导出**：集成 Google ML Kit 中文 / 拉丁离线文字识别，支持从**系统分享面板直接导入票据**，并在本地一键打包生成可打印 **PDF** 与 **Excel** 报销包。

### 7. Impeller GLSL 磨砂液态玻璃与柔和动效
- 自研 `shaders/liquid_glass.frag` Impeller GLSL 着色器，实现 **13-tap 真实 GPU 磨砂模糊**、微蚀刻表面颗粒与 **Fresnel 边缘高光**。
- 采用预乘 Alpha 渲染管线解决 Android Impeller 滚动与切页过程中的边缘裁剪及闪黑问题。
- 全局统一 `BouncingScrollPhysics` 阻尼回弹与克制的微交互反馈，配合等宽数字（`FontFeature.tabularFigures()`）保持金额列严丝合缝。

> **English Summary**
> - **Quick Entry & Offline Mandarin Voice**: On-device `sherpa-onnx` streaming ASR, 6 one-tap accounts, auto-categorization, and a 21-category standalone calculator with direct reimbursement sync.
> - **Multi-Currency Piggy Banks**: Auto-detects Alipay/bank savings entries, supports manual deposits/withdrawals, and aggregates balances using fixed-point `BigInt` exchange rates.
> - **Insights & Visual Analytics**: Collapsible timeline ledger, dual-tone cashflow calendar, seamless flat-cut donut chart with inline drill-down, savings shield, and monthly receipt view.
> - **Smart Multi-Platform Bill Import**: Parses WeChat Pay, Alipay (UTF-8 & GBK), major bank debit/credit statements (ICBC, Bank of Chengdu, etc.), and generic English statements (CSV / XLSX / multi-page PDF) with manual column mapping and fingerprint deduplication.
> - **Subscription Renewal Radar**: Recurring cycle tracking, exact local alarm notifications, renewal calendar, and automatic linkage to daily bookkeeping.
> - **Reimbursements, IOUs & Offline OCR Packs**: Excluded from daily spending yet aggregated in the global overview; supports partial settlements, live amount editing, Google ML Kit offline OCR (Chinese + Latin), system share-sheet receipt import, and PDF / Excel export.
> - **Impeller GLSL Liquid Glass UI**: 13-tap GPU frosted blur, micro-etched grain, Fresnel specular highlights, premultiplied alpha zero-flash rendering, and `BouncingScrollPhysics`.

---

## 隐私与工程保障 / Privacy & Engineering Guarantees

- **100% 离线优先**：所有账本记录、票据原件、OCR 与语音识别均在设备本地完成，无广告 SDK、无远程遥测、无金融导流。
- **SQLCipher v4 本地加密**：通过 Drift + SQLite3 原生资源（SQLCipher v4）加密存储数据库，主密钥由 `flutter_secure_storage` 安全托管。
- **生物识别应用锁**：支持指纹 / 人脸等系统级生物识别解锁，保护本地财务隐私。
- **加密备份与恢复**：提供本地加密备份导出与安全恢复能力，换机迁移由用户自主掌控。
- **禁用系统云端备份**：Android 清单显式声明 `android:allowBackup="false"` 与 `android:fullBackupContent="false"`。
- **金额零浮点误差**：全链路禁用 `double` 存储货币金额，一律使用最小货币单位整数 `amountMinor`（配合 ISO 4217 币种代码与 `BigInt` 定点汇率），并在展示层启用 `FontFeature.tabularFigures()`。
- **本地时区日期口径**：月度汇总、流水日历与近 7 日趋势均基于设备本地日期提取，避免跨 UTC 边界在凌晨时段出现日期倒退。
- **中英双语国际化**：所有界面文案集中维护于 `l10n/` ARB 资源文件（`app_zh.arb` / `app_en.arb`）。

---

## 下载与安装 / Download & Install

前往 GitHub Releases 获取最新 Android 安装包（`arm64-v8a`）：

- **最新版本直达**：[CoinPouch Releases · Latest](https://github.com/hueylorishi86-sys/CoinPouch/releases/latest)
- **全部历史版本**：[All Releases](https://github.com/hueylorishi86-sys/CoinPouch/releases)
- **安装包文件名**：`CoinPouch-v3.2.2-arm64-v8a.apk`

### SHA-256 校验 / Integrity Verification

下载后建议配合对应 Release 附带的 `SHA256SUMS.txt` 核对文件完整性：

```powershell
# Windows PowerShell
Get-FileHash .\CoinPouch-v3.2.2-arm64-v8a.apk -Algorithm SHA256
```

```bash
# Linux / macOS
sha256sum -c SHA256SUMS.txt
```

### 无损覆盖升级 / Lossless In-Place Upgrade

```bash
adb install -r CoinPouch-v3.2.2-arm64-v8a.apk
```

> **重要提示**：Android 包名固定为 `com.leakguard.app`。已安装旧版本的用户请务必使用 `adb install -r`（或直接覆盖安装）升级，**切勿卸载重装**，以确保本地加密数据库完整保留。

---

## 技术架构与目录结构 / Tech Stack & Project Structure

| 分层 / 领域 | 核心技术 / 依赖 |
| :--- | :--- |
| **UI 框架与图形** | Flutter `3.x` · Impeller GLSL (`shaders/liquid_glass.frag`) · Inter / Noto Sans SC |
| **状态管理与路由** | `flutter_riverpod` · `go_router` |
| **本地加密存储** | `drift` · `sqlite3` (SQLCipher v4) · `flutter_secure_storage` |
| **端侧智能识别** | `k2-fsa/sherpa-onnx`（离线流式中文 ASR）· `google_mlkit_text_recognition`（离线 OCR） |
| **导出与账单解析** | `pdf` · `printing` · `excel` · `charset`（UTF-8 / GBK）· `share_plus` |
| **安全与系统能力** | `local_auth` · `flutter_local_notifications` · `timezone` |
| **国际化** | `flutter_localizations` · `intl` · `l10n/` 双语 ARB |

```text
CoinPouch/
├── lib/                 # 应用核心源码
│   ├── app/             # 路由、主题、设计令牌与液态玻璃基础组件
│   ├── core/            # 数据库、金额/汇率、日期、导入导出与工具层
│   ├── features/        # 记账、存钱罐、账单导入、订阅雷达、报销借还、总览与设置
│   └── main.dart        # 应用入口
├── shaders/             # Impeller GLSL 着色器（liquid_glass.frag）
├── l10n/                # 中英双语 ARB 文案资源（app_zh.arb / app_en.arb）
├── assets/              # 内置字体（Inter / Noto Sans SC）与静态图片资源
├── android/             # Android 工程配置（包名 com.leakguard.app）
├── ios/                 # iOS 工程目录
└── test/                # 单元测试与 Widget 测试套件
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

> **包名与正式签名提醒**
> - Android 包名保持 `com.leakguard.app`，用于兼容既有安装的本地加密数据库并实现无损覆盖升级。
> - `android/app/build.gradle.kts` 当前 `release` 构建配置默认使用 `debug` 签名仅供本地自用测试；**公开发布或上架应用商店前，请务必替换为自有的正式签名 Keystore**，切勿将 `*.jks`、`*.keystore` 或 `key.properties` 提交至版本库。

---

## 问题反馈与安全声明 / Feedback & Security

- **Bug 反馈与功能建议**：请前往 [GitHub Issues](https://github.com/hueylorishi86-sys/CoinPouch/issues) 提交复现步骤与环境信息（上传截图前请先脱敏真实金额与个人隐私）。
- **安全漏洞报告**：请勿提交公开 Issue，详见 [SECURITY.md](SECURITY.md) 中的私密反馈指引。
- **版本更新记录**：查看完整里程碑变化请访问 [CHANGELOG.md](CHANGELOG.md)。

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
