<div align="center">
  <img src="docs/images/app_icon.png" alt="小钱兜 CoinPouch Icon" width="112" height="112" />
  <h1>小钱兜 · CoinPouch</h1>
  <p><strong>100% 离线优先的个人记账、存钱罐、账单导入、订阅雷达与报销借还助手</strong></p>
  <p>Offline-first personal bookkeeping, piggy banks, bill import, subscription radar &amp; reimbursement ledger.</p>
  <p><strong>当前版本 / Current Version: <code>v3.2.2</code></strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter 3.x" />
    <img src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?logo=android&logoColor=white" alt="Android API 24+" />
    <img src="https://img.shields.io/badge/Database-SQLCipher%20Encrypted-2E7D32" alt="SQLCipher Encrypted" />
    <img src="https://img.shields.io/badge/Privacy-Offline--First-1565C0" alt="Offline-First" />
    <img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT License" />
  </p>
</div>

---

## 核心功能 / Key Features

- **随心记与离线中文语音记账** — 内置 21 大类收支分类、独立数字计算器键盘；集成端侧 `sherpa-onnx` 离线流式中文语音识别，无需联网即可口述记账。
- **存钱罐与多币种汇总** — 支持多目标存钱罐、进度追踪、自动识别账单中的攒钱流水，并以定点整数汇率汇总多币种资产。
- **一键导入多平台账单** — 支持微信支付、支付宝（含 GBK 编码与历史回单）、主流银行借记卡/信用卡及通用英文银行账单的 CSV / XLSX / PDF 智能解析，支持列映射与指纹去重。
- **订阅续费雷达** — 自动追踪周期性订阅与扣费提醒，支持本地精确闹钟通知与续费日历。
- **报销借还与分次结清** — 报销、借出、待还独立于日常支出但可在总览聚合展示；支持分次结清、实时改额与未结清余额自动汇总。
- **端侧 OCR 与 PDF / Excel 报销包导出** — 集成 Google ML Kit 中文/拉丁离线识别，本地一键打包可打印 PDF 与 Excel 报销清单，支持系统分享面板直接导入票据。
- **磨砂液态玻璃视觉与柔和动效** — 基于 Impeller GLSL 着色器实现磨砂液态玻璃卡片与通透导航栏，搭配克制的交互反馈与等宽数字排版。

> **English Summary**
> - **Quick Bookkeeping & Offline Chinese Voice Input** with 21 categories, built-in calculator pad, and on-device `sherpa-onnx` streaming Mandarin ASR.
> - **Multi-Currency Piggy Banks** aggregated with fixed-point integer exchange rates.
> - **Smart Bill Import** for WeChat Pay, Alipay (UTF-8 / GBK), major bank debit/credit statements (CSV / XLSX / PDF), with deduplication fingerprints and manual column mapping fallback.
> - **Subscription Renewal Radar** with local exact-alarm reminders.
> - **Reimbursements & IOUs** featuring partial repayments, live amount editing, and accurate remaining/settled aggregation.
> - **On-Device OCR & Export** via Google ML Kit (Chinese + Latin) plus local PDF & Excel reimbursement pack export.
> - **Impeller GLSL Frosted Liquid Glass UI** with smooth motion and tabular numerals (`FontFeature.tabularFigures()`).

---

## 隐私与工程保障 / Privacy & Engineering Guarantees

- **100% 离线优先**：所有记账流水、票据原件与识别过程默认在设备本地完成，无广告 SDK、无追踪遥测、无金融导流模块。
- **SQLCipher 本地加密数据库**：业务数据通过 Drift + SQLite3 原生资源（SQLCipher v4）加密存储于应用私有沙箱，并由 `flutter_secure_storage` 管理密钥。
- **禁止系统云端备份**：Android 清单显式配置 `android:allowBackup="false"` 与 `android:fullBackupContent="false"`。
- **金额零浮点误差**：领域层、数据库与导出计算均禁止使用 `double` 存储货币金额，一律采用最小货币单位整数 `amountMinor`（配合 ISO 4217 币种代码与 `BigInt` 定点汇率）。
- **本地时区日期口径**：月度统计、日历与近 7 日趋势均基于设备本地日期计算，避免跨 UTC 边界出现日期偏移。
- **中英双语国际化**：所有界面文案集中管理于 `l10n/` ARB 资源文件。

---

## 下载与安装 / Download

请前往 GitHub Releases 下载最新 Android 安装包（`arm64-v8a`）：

- **安装包文件**：`CoinPouch-v3.2.2-arm64-v8a.apk`
- **发布页面**：[`https://github.com/<你的GitHub用户名>/<仓库名>/releases/latest`](https://github.com/<你的GitHub用户名>/<仓库名>/releases/latest)
- **SHA-256 校验**：每个 Release 均附带 `SHA256SUMS.txt`，建议安装前核对校验值。

> ⚠️ 请将上方链接中的 `<你的GitHub用户名>/<仓库名>` 替换为你实际的 GitHub 仓库地址。
>
> 已安装旧版本的用户可通过 `adb install -r` 覆盖升级（包名保持 `com.leakguard.app` 不变，本地加密数据库完整保留，请勿卸载重装）。

---

## 从源码构建 / Build from Source

### 环境要求 / Prerequisites

- Flutter `3.x`（推荐 `stable` 通道；Dart SDK `^3.14.4`）
- Android SDK（`compileSdk 36` / `minSdk 24` / `targetSdk 35`）与 JDK 17

### 常用命令 / Commands

```bash
# 1. 拉取依赖
flutter pub get

# 2. 静态代码检查
flutter analyze --no-pub

# 3. 运行单元测试与 Widget 测试
flutter test --no-pub -j 1

# 4. 构建 arm64-v8a Release APK
flutter build apk --release --split-per-abi --target-platform android-arm64 --no-pub
```

> **关于 Android 包名与签名密钥的说明**
> - 当前 Android 包名固定为 `com.leakguard.app`，以保证本地加密库与已有安装版本可无损覆盖升级。
> - `android/app/build.gradle.kts` 当前的 `release` 构建配置使用 `debug` 签名密钥仅供本地自用测试；**公开发布或上架应用商店前，请务必替换为自有的正式签名 Keystore**，且切勿将 `*.jks`、`*.keystore` 或 `key.properties` 提交至代码仓库。

---

## 界面截图 / Screenshots

> 目前尚未附带应用截图。你可以在真机截图（建议先脱敏真实金额与隐私信息）后放入 [`docs/screenshots/`](docs/screenshots/) 目录，并在下方补充图片引用。

---

## 开源致谢 / Third-Party Attributions

- **[k2-fsa/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)** (Apache-2.0) — 离线流式中文语音识别引擎
- **[Flutter](https://flutter.dev/)** — 跨平台 UI 框架
- **[Riverpod](https://riverpod.dev/)** & **[GoRouter](https://pub.dev/packages/go_router)** — 状态管理与声明式路由
- **[Drift](https://drift.simonbinder.eu/)** & **[SQLCipher](https://www.zetetic.net/sqlcipher/)** — 本地加密关系型数据库
- **[Google ML Kit](https://developers.google.com/ml-kit)** — 端侧离线文字识别（中文与拉丁文）
- **[Inter](https://rsms.me/inter/)** & **[Noto Sans SC](https://fonts.google.com/noto/specimen/Noto+Sans+SC)** — SIL Open Font License 字体（许可文件见 `assets/fonts/`）

---

## 许可协议 / License

本项目采用 [MIT License](LICENSE) 开源。
