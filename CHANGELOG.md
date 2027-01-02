# Changelog / 更新日志

本项目遵循语义化版本记录，自 `v1.0.0` 起作为首个公开正式发布基线，完整安装包请见 GitHub Releases。

## v1.1.0 (`1.1.0+2`, Android `versionCode=2002`)

### 问题修复 / Bug Fixes
- **权限状态实时独立检测**：通知、精确闹钟、麦克风、相机四项权限改为独立实时检测，并在应用恢复前台（`onResume`）时自动刷新状态。
- **切页与总览闪烁修复**：修复快速切换底部 Tab 闪烁以及点击总览页面时闪烁/重置的问题（引入 Tab Keep-Alive 保活、滚动位置持久化与入场动效单次播放）。

### 明文 CSV 导出与备份提醒 / Plaintext CSV Export & Backup Reminder
- **6 张 UTF-8 BOM CSV 全量导出**：支持导出符合 RFC 4180 规范的 6 份 UTF-8 BOM 明文 CSV 文件，采用 `.tmp` 原子写入重命名机制，导出前提供明文风险提示弹窗。
- **30 天加密备份提醒**：新增 30 天未执行加密备份的定时提醒，支持 7 天稍后提醒（Snooze）。

### 视觉与交互三件套 / UI Trio
- **克制的 `liquid_glass_widgets` 液态玻璃**：应用于顶栏、底部导航 Dock 与首页核心卡片，内置液态玻璃开关及 `<50fps` 自动降级保护。
- **`lucide_icons_flutter` 与品牌徽章**：全局升级为 Lucide 线性图标（Release 构建 `lucide.ttf` tree-shake 缩减 98.5%）并补充微信/支付宝专属品牌图标。
- **iOS 风格弹簧按压与转场**：引入 iOS 弹簧按压微交互与 Cupertino 风格页面转场动效。

### 往来账与月度目标 / Balances & Monthly Goals
- **「报销借还」更名为「往来账」**：界面展示统一升级为「往来账」，新增谁欠谁汇总视图、到期日徽章、≤ 3 步快捷操作（记一笔 / 催一催 / 结清）以及纯离线催还文案生成器。
- **「护财战果盾」升级为「月度目标」**：重构为按月自动重置的月度目标体系，支持自定义月度目标配置，并修复 `360dp` 窄屏与 `2.0x` 大字体下的布局溢出问题。

### iOS 自测适配 / iOS Self-Test Adaptation
- 新增 `PlatformCapabilities` 跨平台能力抽象、`Info.plist` 中英双语权限说明与 `ITSAppUsesNonExemptEncryption=false`、`AppDelegate.swift` 原生通道适配、`IPHONEOS_DEPLOYMENT_TARGET=15.5` 配置，以及完整自测构建文档 [`docs/IOS_SELF_TEST_GUIDE.md`](docs/IOS_SELF_TEST_GUIDE.md)。

### v3 体验打磨与关键修复 / v3 Polish & Bugfixes
- **切月 / 高速切 Tab 零转圈闪烁与状态保持**：保留上次数据与 `PageStorage` 滚动位置，消除记账页切月及总览页瞬态转圈闪烁，并修复 `360dp` 窄屏英文 `_AccountMicroChip` 溢出。
- **「往来账」净额主卡与 ≤ 3 步交互重做**：以净往来为主视觉，双列「别人欠我（应收）」/「我欠别人（应付）」直达筛选、按到期紧迫度排序并展示 7 日内提醒角标，催还文案仅限未结清应收卡片。
- **设置持久化落盘**：主题、语言、默认币种持久化至 `app_preferences_v1.json`（含 revision 防竞态），加固视觉偏好存储（`flush: true` 与 `isLoaded` 守卫）及应用锁并发防覆盖。
- **修复记账时误跳转至报销板块**：增加 `_isVisibleInWorkspace` / `_hasHydrated` 与 revision 守卫，切回记账模式时清理残留 `action`/`filter` 参数。
- **真 Impeller `GlassQuality.premium` 液态玻璃重做**：升级核心玻璃组件光学参数，仅对总览 4 张顶部 Bento 卡与记账顶部 3 张卡片启用液态玻璃，滚动列表保持零额外着色器开销。
- **微信 / 支付宝透明矢量品牌图标**：新增 `WeChatBrandGlyph` / `AlipayBrandGlyph` 透明底矢量图标并与 Lucide 线性图标笔触统一。
- **LTPO / 三缓冲真机 FPS 自动降级误判修复**：改用 `max(build, raster)` 排除 VSync 排队耗时，支持手动开启永久覆盖自动降级，并通过 `fpsMetricVersion = 2` 自动恢复 v1 误判降级状态。

### 体积与升级说明 / Size & Upgrade Notes
- **APK 体积**：仅含 `arm64-v8a`，实测 `101.42 MB`（`106,346,872` bytes，较 `v1.0.0` 基线 `105,614,570` bytes `+0.70 MB`）。
- **无损升级**：已安装正式签名版 `v1.0.0`（`com.hueylorishi.coinpouch`）的用户可直接覆盖升级，无需卸载。

## v1.0.0 (`1.0.0+1`, Android `versionCode=2001`)
首个公开正式发布基线（Clean Public Release Baseline），包名统一为 `com.hueylorishi.coinpouch`，采用正式 RSA-4096 Release 签名（`CN=CoinPouch`）。

### 安全与存储加固 / Security & Storage Hardening
- **数据库与运行时自检**：数据库命名统一为 `coinpouch_v1.db`（启动时自动从旧文件名 `leakguard_v1.db` 无损重命名迁移），并增加 `PRAGMA cipher_version;` SQLCipher 运行时加密自检。
- **加密备份 `LGBK` v2 与原子恢复**：升级备份格式至 `LGBK` v2（AES-256-GCM + 600,000 次 PBKDF2 迭代，向后兼容 v1）；恢复前自动创建预恢复快照，并通过原子保险库切换降低中断风险。
- **附件保险库 `CPVF` v1**：票据原件采用逐文件 AES-256-GCM 加密存储（`CPVF` v1），绑定路径作为 AAD 防止密文替换。
- **应用锁升级**：支持生物识别解锁及 PIN / 8–64 位混合口令（600,000 次 PBKDF2 派生），加入持久化指数退避锁定机制。
- **零网络权限**：合并后的 Release APK 经 `aapt2 dump permissions` 核验不包含 `INTERNET`、`ACCESS_NETWORK_STATE` 或 `USE_EXACT_ALARM` 权限。
- **全面命名统一**：代码、包名、通道前缀及组件命名全面统一为 `CoinPouch*`（`com.hueylorishi.coinpouch`）。

### 核心功能 / Core Features
- **随心记与离线流式中文语音记账**：内置 `sherpa-onnx` 离线流式中文语音识别、6 大常用账户与独立 21 大类收支计算器。
- **多币种存钱罐与零浮点金额**：全链路整数 `amountMinor` 与 `BigInt` 定点汇率汇总。
- **多维度分析**：折叠时间线、双色流水日历、直角平切无隙圆环图及内联下钻、护财战果盾与月度小票。
- **多平台账单导入**：支持微信支付、支付宝（UTF-8 / GBK）、主流银行 CSV / XLSX / 多页 PDF 解析、手动列映射与指纹去重。
- **订阅续费雷达**：周期管理、本地闹钟提醒（`SCHEDULE_EXACT_ALARM`）与续费日历联动。
- **报销借还与端侧 OCR 报销包**：支持分次结清、实时改额、`remainingAmount` / `settledAmount` 精确统计、Google ML Kit 离线 OCR、系统分享导入及 PDF / Excel 导出。
- **Impeller GLSL 磨砂液态玻璃**：13-tap 真实 GPU 磨砂模糊、Fresnel 边缘高光、浅/深双色模式与 `BouncingScrollPhysics` 阻尼滚动。

### 体积与迁移说明 / Size & Migration Notes
- **APK 体积**：仅含 `arm64-v8a`，约 `100.72 MB`（内置离线流式中文 ASR 模型与 `sherpa-onnx` 运行时、ML Kit 离线 OCR 及离线中文字体）。
- **旧版迁移**：由旧版 debug 签名 `com.leakguard.app` 升级的用户无法直接覆盖安装；请先在旧版导出加密备份，安装新版后导入恢复（兼容 v1 / v2 备份）。
