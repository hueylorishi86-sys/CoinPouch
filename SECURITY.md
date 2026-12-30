# Security Policy / 安全政策

## 安全与隐私设计 / Security & Privacy Design

小钱兜（CoinPouch）从架构上坚持本地优先与最小权限原则：

- **本地加密存储**：所有账本、订阅、存钱罐及报销记录均存储于应用私有沙箱中的 SQLCipher v4 加密 SQLite 数据库（密钥通过 `flutter_secure_storage` 管理）。
- **禁用自动备份**：`android:allowBackup="false"` 与 `android:fullBackupContent="false"` 防止敏感账务数据被静默同步到云端。
- **零广告与零遥测**：应用不包含任何广告 SDK、第三方行为埋点或金融导流模块，所有 OCR、语音识别与导出能力均在设备端离线完成。
- **金额精度安全**：核心货币计算严格使用最小货币单位整数 `amountMinor` 与定点整数汇率 `BigInt`，杜绝浮点精度漂移。

## 签名密钥与仓库安全 / Signing Key Hygiene

- 请勿向仓库提交任何签名证书（`*.jks`、`*.keystore`）、`key.properties`、`local.properties`、`.env` 文件或包含真实个人信息的账单、发票及数据库文件（`*.db` / `*.sqlite`）。
- 若你从源码自行打包并计划公开发布或上架应用商店，请先在 `android/app/build.gradle.kts` 中将 `release` 签名配置替换为正式 Keystore（当前默认使用 `debug` 密钥仅供本地测试）。

## 漏洞反馈 / Reporting a Vulnerability

如果你发现了安全漏洞或隐私泄漏风险，**请不要直接提交公开 Issue**。

请通过本仓库的 **GitHub Security Advisories**（`Security` → `Advisories` → `Report a vulnerability`）提交私密报告，并尽量附带：

1. 问题复现步骤或最小示例（请移除任何真实账单与个人隐私数据）
2. 影响版本与设备环境（Android 版本、机型、是否为源码自建包）
3. 你期望的修复建议或影响评估

我们会在确认后尽快评估并发布修复版本。
