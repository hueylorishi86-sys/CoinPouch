# Changelog / 更新日志

本项目遵循语义化版本记录，自 `v1.0.0` 起作为首个公开正式发布基线，完整安装包请见 GitHub Releases。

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
