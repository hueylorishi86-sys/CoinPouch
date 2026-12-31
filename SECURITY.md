# Security Policy / 安全政策

## 安全与隐私设计 / Security & Privacy Design

小钱兜（CoinPouch，`com.hueylorishi.coinpouch`）从架构上坚持本地优先、离线运行与最小权限原则：

- **零网络权限**：合并后的正式 Release APK（经 `aapt2 dump permissions` 验证）不申请 `INTERNET`、`ACCESS_NETWORK_STATE` 或 `USE_EXACT_ALARM` 权限，从系统权限层杜绝静默联网与数据外传。
- **SQLCipher v4 本地加密与运行时自检**：所有账本、订阅、存钱罐及报销记录均存储于应用私有沙箱中的 `coinpouch_v1.db`（启动时自动从旧名 `leakguard_v1.db` 无损重命名迁移），打开数据库时执行 `PRAGMA cipher_version;` 自检以确保 SQLCipher 实际生效；密钥由 `flutter_secure_storage` 管理。
- **加密备份 `LGBK` v2 与原子恢复**：支持导出 `LGBK` v2 加密备份（AES-256-GCM + 600,000 次 PBKDF2 迭代，向后兼容 v1）；恢复前自动创建预恢复快照并执行原子保险库切换，避免写入中断损坏本地数据。
- **附件保险库 `CPVF` v1**：票据附件采用逐文件 AES-256-GCM 加密（`CPVF` v1），并以路径作为 AAD 绑定，防止密文被跨路径置换。
- **应用锁与防爆破退避**：支持系统生物识别解锁与 PIN / 8–64 位混合口令（600,000 次 PBKDF2 派生），错误尝试触发持久化指数退避锁定。
- **禁用自动备份**：`android:allowBackup="false"` 与 `android:fullBackupContent="false"` 防止敏感账务数据被静默同步到云端。
- **零广告与零遥测**：应用不包含任何广告 SDK、第三方行为埋点或金融导流模块，所有 OCR、语音识别与导出能力均在设备端离线完成。
- **金额精度安全**：核心货币计算严格使用最小货币单位整数 `amountMinor` 与定点整数汇率 `BigInt`，杜绝浮点精度漂移。

## 签名密钥与仓库安全 / Signing Key Hygiene

- 正式发行包采用 RSA-4096 Release 证书签名（`CN=CoinPouch`），签名密钥与 `android/key.properties` 仅保存在仓库之外，**绝不提交至代码库**。
- 请勿向仓库提交任何签名证书（`*.jks`、`*.keystore`）、`key.properties`、`local.properties`、`.env` 文件或包含真实个人信息的账单、发票及数据库文件（`*.db` / `*.sqlite`）。
- 若你从源码自行打包并计划公开发布或上架应用商店，请自行生成并妥善保管你的正式 Keystore，并通过本地 `android/key.properties` 配置签名。

## 权限与完整性自检 / Self-Verification

```bash
# 核对安装包 SHA-256
sha256sum -c SHA256SUMS.txt

# 核对正式签名证书（应包含 CN=CoinPouch，无 Android Debug）
apksigner verify --print-certs CoinPouch-v1.0.0-arm64-v8a.apk

# 核对合并后权限（不应出现 INTERNET / ACCESS_NETWORK_STATE / USE_EXACT_ALARM）
aapt2 dump permissions CoinPouch-v1.0.0-arm64-v8a.apk
```

## 漏洞反馈 / Reporting a Vulnerability

如果你发现了安全漏洞或隐私泄漏风险，**请不要直接提交公开 Issue**。

请通过本仓库的 **GitHub Security Advisories**（`Security` → `Advisories` → `Report a vulnerability`）提交私密报告，并尽量附带：

1. 问题复现步骤或最小示例（请移除任何真实账单与个人隐私数据）
2. 影响版本与设备环境（Android 版本、机型、是否为源码自建包）
3. 你期望的修复建议或影响评估

我们会在确认后尽快评估并发布修复版本。
