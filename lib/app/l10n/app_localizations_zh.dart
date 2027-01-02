// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => '小钱兜';

  @override
  String get appName => '小钱兜';

  @override
  String get navOverview => '总览';

  @override
  String get navClaims => '往来账';

  @override
  String get navSubscriptions => '订阅';

  @override
  String get navSettings => '我的';

  @override
  String get badgeLocalOffline => '本地加密';

  @override
  String get actionSave => '保存';

  @override
  String get actionCancel => '取消';

  @override
  String get actionDelete => '删除';

  @override
  String get actionEdit => '编辑';

  @override
  String get actionRetry => '重试';

  @override
  String get actionUndo => '撤销';

  @override
  String get actionClose => '关闭';

  @override
  String get actionCopy => '复制';

  @override
  String get actionConfirm => '确认';

  @override
  String get actionDone => '完成';

  @override
  String get actionBack => '返回';

  @override
  String get actionMore => '更多操作';

  @override
  String get actionSearch => '搜索';

  @override
  String get actionClearFilter => '清除筛选';

  @override
  String get feedbackCopied => '已复制到剪贴板';

  @override
  String get commonAll => '全部';

  @override
  String get commonToday => '今天';

  @override
  String get commonYesterday => '昨天';

  @override
  String get commonLoading => '加载中...';

  @override
  String get commonOptional => '选填';

  @override
  String get commonRequired => '必填';

  @override
  String get commonModulePlaceholderTitle => '模块入口已就绪';

  @override
  String get commonModulePlaceholderSubtitle => '应用导航壳已完成接入与验证。';

  @override
  String commonItemCount(int count) {
    return '共 $count 项';
  }

  @override
  String commonIncludesCurrencies(String breakdown) {
    return '含 $breakdown';
  }

  @override
  String get statusClaimDraft => '草稿';

  @override
  String get statusClaimPending => '待提交';

  @override
  String get statusClaimSubmitted => '审批中';

  @override
  String get statusClaimReimbursed => '已到账';

  @override
  String badgeDeadlineDays(int days) {
    return '剩 $days 天截止';
  }

  @override
  String get badgeOverdue => '已超期';

  @override
  String badgePayoutDelayed(int days) {
    return '已提交 $days 天未到账';
  }

  @override
  String get badgeOcrVerified => 'OCR 已核对';

  @override
  String get badgeOcrReview => '待核对';

  @override
  String get badgeMissingReceipt => '缺发票原件';

  @override
  String get badgeDuplicate => '疑似重复';

  @override
  String get statusSubActive => '生效中';

  @override
  String get statusSubTrial => '试用期';

  @override
  String badgeDueInDays(int days) {
    return '$days 天后扣款';
  }

  @override
  String get badgeDueToday => '今日扣款';

  @override
  String get statusSubPendingCancel => '待退订';

  @override
  String get statusSubCancelled => '已取消';

  @override
  String get categoryTransport => '交通';

  @override
  String get categoryMeal => '餐饮';

  @override
  String get categoryLodging => '住宿';

  @override
  String get categoryOffice => '办公';

  @override
  String get categoryTelecom => '通信';

  @override
  String get categoryOther => '其他';

  @override
  String get subCategoryAi => 'AI 工具';

  @override
  String get subCategoryStreaming => '影音会员';

  @override
  String get subCategoryCloud => '云盘存储';

  @override
  String get subCategoryProductivity => '效率软件';

  @override
  String get subCategoryMusic => '音乐会员';

  @override
  String get subCategoryTelecom => '通信宽带';

  @override
  String get subCategoryFitness => '运动健身';

  @override
  String get subCategoryReading => '阅读学习';

  @override
  String get subCategoryOther => '其他';

  @override
  String get billingCycleWeekly => '每周';

  @override
  String get billingCycleMonthly => '每月';

  @override
  String get billingCycleQuarterly => '每季';

  @override
  String get billingCycleYearly => '每年';

  @override
  String billingCycleCustomDays(int days) {
    return '每 $days 天';
  }

  @override
  String get billingCycleCustomLabel => '自定义天数';

  @override
  String get billingChannelAlipay => '支付宝免密';

  @override
  String get billingChannelWechatPay => '微信支付';

  @override
  String get billingChannelGooglePlay => 'Google Play';

  @override
  String get billingChannelAppleIap => 'App Store';

  @override
  String get billingChannelCreditCard => '信用卡';

  @override
  String get billingChannelBankDebit => '银行卡代扣';

  @override
  String get billingChannelPaypal => 'PayPal';

  @override
  String get billingChannelWebStripe => '网页 / Stripe';

  @override
  String get billingChannelOther => '其他渠道';

  @override
  String get dashboardKpiPendingClaims => '待收回垫付款';

  @override
  String dashboardKpiPendingClaimsSub(int count) {
    return '$count 个进行中项目';
  }

  @override
  String get dashboardKpiUpcomingSubs => '未来 30 天订阅';

  @override
  String dashboardKpiUpcomingSubsSub(int count) {
    return '即将扣款 $count 笔';
  }

  @override
  String get dashboardUrgentHeader => '紧急提醒';

  @override
  String get dashboardUrgentAllClear => '一切正常 — 未来 7 天暂无扣款或报销截止';

  @override
  String get dashboardQuickActions => '快捷操作';

  @override
  String get dashboardQuickScan => '拍发票';

  @override
  String get dashboardQuickImportPdf => '导电子票';

  @override
  String get dashboardQuickAddSub => '记订阅';

  @override
  String get dashboardActionReviewSub => '查看 / 取消路径';

  @override
  String get dashboardActionExportPack => '去导出';

  @override
  String get dashboardActionFollowUp => '跟进 / 标已到账';

  @override
  String get dashboardEmptyTitle => '守住每一笔垫付报销与自动续费';

  @override
  String get dashboardEmptyBody => '全部数据仅在手机本地加密存储。拍下第一张发票或记录一个订阅即可开始。';

  @override
  String get dashboardEmptyPrimaryCta => '拍第一张发票';

  @override
  String get dashboardEmptySecondaryCta => '记第一个订阅';

  @override
  String get dashboardLockTooltip => '锁定应用';

  @override
  String get dashboardSettingsTooltip => '打开设置';

  @override
  String get permissionBannerTitle => '开启精准提醒，防止锁屏漏报扣款';

  @override
  String get permissionBannerBody => '请授予通知与精准闹钟权限，并在系统设置中关闭省电限制。';

  @override
  String get permissionBannerAction => '去开启';

  @override
  String get permissionOemTipsTitle => '国产系统后台保活建议（小米 / 华为 / OPPO / vivo）';

  @override
  String get permissionOemTipsBody => '请在系统应用信息中允许自启动并将省电策略设为「无限制」，确保扣款提醒准时送达。';

  @override
  String get claimsTitle => '往来账';

  @override
  String get claimsNewButton => '新建项目';

  @override
  String get claimsSearchHint => '搜索往来事由、对象或发票号';

  @override
  String get claimsSummaryOutOfPocket => '待收回垫付';

  @override
  String get claimsSummaryReimbursed => '已收回总额';

  @override
  String get claimDetailTitle => '报销单详情';

  @override
  String get claimExportCta => '一键导出报销包 (PDF + Excel)';

  @override
  String get claimAddReceipt => '添加票据';

  @override
  String get claimUploadMissing => '补传';

  @override
  String claimReceiptsHeader(int count) {
    return '票据明细 ($count)';
  }

  @override
  String claimMissingCount(int count) {
    return '缺 $count 张票';
  }

  @override
  String claimDeadlineLabel(String date) {
    return '截止：$date';
  }

  @override
  String claimBudgetUsage(String spent, String budget, int percent) {
    return '$spent / $budget ($percent%)';
  }

  @override
  String get claimMarkPending => '标记为待提交';

  @override
  String get claimMarkSubmitted => '标记已提交';

  @override
  String get claimMarkReimbursed => '标记已到账';

  @override
  String get claimStatusUpdated => '报销状态已更新';

  @override
  String get claimCreateDialogTitle => '新建报销项目';

  @override
  String get claimEditDialogTitle => '编辑报销项目';

  @override
  String get claimProjectTitleLabel => '项目名称 *';

  @override
  String get claimBaseCurrencyLabel => '主币种 *';

  @override
  String get claimBudgetLabel => '预算上限（选填）';

  @override
  String get claimDeadlineFieldLabel => '报销截止日期';

  @override
  String get claimDeleteConfirmTitle => '删除该报销项目？';

  @override
  String claimDeleteConfirmBody(int count) {
    return '将永久删除该项目及其包含的 $count 条费用与附件原件。';
  }

  @override
  String get claimEmptyTitle => '还没有报销项目';

  @override
  String get claimEmptyBody => '按出差或月份新建报销项目，自动整理票据并一键导出 PDF 与 Excel。';

  @override
  String get claimEmptyCreateCta => '新建第一个报销项目';

  @override
  String get claimNoReceiptsTitle => '为该项目添加第一张票据';

  @override
  String get claimNoReceiptsScanCta => '拍照 / 导入票据';

  @override
  String get claimNoReceiptsManualCta => '手动记一笔';

  @override
  String get claimAttachmentPdf => '已附 PDF 电子票';

  @override
  String get claimAttachmentPhoto => '已附照片原件';

  @override
  String get claimAttachmentMissingFile => '原件文件缺失 — 点击重新关联';

  @override
  String get receiptConfirmTitle => '确认票据信息';

  @override
  String get receiptEditTitle => '编辑票据';

  @override
  String get receiptScanningBanner => '正在端侧离线识别票据文字...';

  @override
  String receiptAutoFilledBanner(int count) {
    return 'OCR 已自动填充 $count 项 · 请核对琥珀色高亮字段';
  }

  @override
  String get receiptOcrFailedBanner => '未能清晰识别文字，请手动填写（票据原件已保留）';

  @override
  String get receiptVerifyOcrHelper => '请核对识别结果';

  @override
  String get receiptDuplicateTitle => '检测到疑似重复发票';

  @override
  String receiptDuplicateBody(String merchant, String amount, String project, String date) {
    return '与「$project」中 $date 的「$merchant · $amount」高度相似';
  }

  @override
  String get receiptDuplicateKeep => '仍然保留';

  @override
  String get receiptDuplicateView => '查看已有记录';

  @override
  String get receiptRetake => '重拍';

  @override
  String get receiptCrop => '裁切';

  @override
  String get receiptRawOcr => 'OCR 原文';

  @override
  String get receiptRawOcrSheetTitle => 'OCR 识别原文';

  @override
  String get receiptAttachBanner => '附加发票照片或 PDF（选填 — 可稍后补传）';

  @override
  String get receiptExchangeRateLabel => '参考汇率';

  @override
  String receiptConvertedPreview(String amount, String currency) {
    return '≈ $amount $currency';
  }

  @override
  String get receiptCreateProjectOption => '新建报销项目';

  @override
  String get fieldAmountLabel => '金额 *';

  @override
  String get fieldDateLabel => '消费日期 *';

  @override
  String get fieldMerchantLabel => '商户名称';

  @override
  String get fieldCategoryLabel => '费用类别 *';

  @override
  String get fieldProjectLabel => '归属报销项目 *';

  @override
  String get fieldInvoiceNoLabel => '发票号码';

  @override
  String get fieldNotesLabel => '备注';

  @override
  String get receiptSaveCta => '保存票据';

  @override
  String get receiptSavingCta => '正在保存...';

  @override
  String get receiptSavedFeedback => '票据已保存';

  @override
  String get discardChangesTitle => '放弃未保存的修改？';

  @override
  String get discardChangesBody => '离开当前页面后，已填写的内容将不会保存。';

  @override
  String get discardChangesConfirm => '放弃';

  @override
  String get discardChangesKeep => '继续编辑';

  @override
  String get subsTitle => '固定订阅雷达';

  @override
  String get subsNewTitle => '新增订阅';

  @override
  String get subsEditTitle => '编辑订阅';

  @override
  String get subsDetailTitle => '订阅详情';

  @override
  String get subsViewMonthly => '月均';

  @override
  String get subsViewAnnual => '年化';

  @override
  String get subsMonthlySpendLabel => '本月固定支出';

  @override
  String get subsAnnualSpendLabel => '年化固定支出';

  @override
  String subsActiveCount(int count) {
    return '生效中：$count';
  }

  @override
  String subsTrialCount(int count) {
    return '试用期：$count';
  }

  @override
  String subsPotentialSavings(String amount) {
    return '待退订可省 $amount/月';
  }

  @override
  String get subsFilterDueSoon => '7天内扣款';

  @override
  String get subsBucketDueToday => '今日扣款 / 试用将转正';

  @override
  String get subsBucketNext7Days => '未来 7 天';

  @override
  String get subsBucketThisMonth => '本月内';

  @override
  String get subsBucketLater => '更晚扣款';

  @override
  String get subsBucketCancelled => '已取消';

  @override
  String get subsCancelGuideLabel => '取消路径备忘';

  @override
  String get subsCancelGuideHint => '例如：支付宝 → 设置 → 支付设置 → 免密支付/自动扣款';

  @override
  String get subsMarkRenewed => '已续费';

  @override
  String get subsMarkPendingCancel => '标记待退';

  @override
  String get subsMarkCancelled => '已取消';

  @override
  String get subsFreeTrialToggle => '免费试用期';

  @override
  String get subsNextBillingLabel => '下次扣款日 *';

  @override
  String get subsTrialEndsLabel => '试用结束日 *';

  @override
  String get subsBillingCycleLabel => '扣款周期 *';

  @override
  String get subsCustomDaysLabel => '自定义周期（天）*';

  @override
  String get subsPaymentChannelLabel => '扣款渠道';

  @override
  String get subsReminderOffsetsLabel => '提前提醒时间';

  @override
  String subsReminderOffsetDays(int days) {
    return '提前 $days 天';
  }

  @override
  String get subsReminderSameDay => '扣款当天';

  @override
  String get subsTemplatesHeader => '常用订阅模板';

  @override
  String get subsTemplatesSearchHint => '搜索模板（如 ChatGPT、iCloud、B站大会员）';

  @override
  String get subsTemplateCustom => '自定义订阅';

  @override
  String get subsEmptyTitle => '还没有记录固定订阅';

  @override
  String get subsEmptyBody => '添加视频会员、AI 工具或免费试用，扣款前提前在锁屏强提醒。';

  @override
  String get subsEmptyPrimaryCta => '从模板添加订阅';

  @override
  String subsFilterEmpty(String filter) {
    return '没有匹配「$filter」的订阅记录';
  }

  @override
  String get subsResyncReminders => '重新校准提醒';

  @override
  String get quickCaptureTitle => '快速录入';

  @override
  String get quickCaptureCamera => '拍照识别发票 / 收据';

  @override
  String get quickCaptureCameraSub => '自动裁切 · 端侧离线识别';

  @override
  String get quickCaptureGallery => '从相册导入截图';

  @override
  String get quickCaptureGallerySub => '支持微信账单、打车与外卖截图';

  @override
  String get quickCapturePdf => '导入电子发票 PDF';

  @override
  String get quickCapturePdfSub => '支持数电票、增值税发票与行程单';

  @override
  String get quickCaptureSub => '记一笔固定订阅';

  @override
  String get quickCaptureSubSub => '设置扣款前强提醒与取消路径';

  @override
  String get quickCaptureManual => '先记一笔（稍后补传发票原件）';

  @override
  String get exportSheetTitle => '导出报销材料包';

  @override
  String get exportOptionPdf => '合并 A4 PDF（汇总封面 + 全部票据）';

  @override
  String get exportOptionExcel => '标准 Excel 明细表（.xlsx · 含 SUM 公式）';

  @override
  String get exportLayoutOneUp => '每页 1 张';

  @override
  String get exportLayoutTwoUp => '每页 2 张拼版';

  @override
  String exportMissingWarning(int count) {
    return '有 $count 条费用未上传发票原件，导出时将在汇总表与 Excel 中标为「缺票」。';
  }

  @override
  String get exportSelectFormatError => '请至少选择一种导出格式（PDF 或 Excel）';

  @override
  String get exportGenerateCta => '生成报销包';

  @override
  String exportProgressStep(int current, int total) {
    return '正在处理第 $current/$total 张票据...';
  }

  @override
  String get exportProgressExcel => '正在生成 Excel 明细表...';

  @override
  String get exportReadyTitle => '报销包已生成';

  @override
  String get exportShareCta => '一键分享报销包';

  @override
  String get exportSaveDownloadsCta => '保存到下载目录';

  @override
  String get exportMarkSubmittedPrompt => '已发给财务？切换为「审批中」以开启 15 天未到账提醒。';

  @override
  String get exportMarkSubmittedCta => '标记审批中';

  @override
  String get exportSkipBrokenCta => '跳过损坏文件继续导出';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsSectionGeneral => '偏好设置';

  @override
  String get settingsSectionSecurity => '隐私与安全';

  @override
  String get settingsSectionData => '本地备份与恢复';

  @override
  String get settingsSectionNotifications => '提醒权限状态';

  @override
  String get settingsSectionAbout => '关于';

  @override
  String get settingsThemeLabel => '外观主题';

  @override
  String get settingsThemeSystem => '跟随系统';

  @override
  String get settingsThemeLight => '浅色模式';

  @override
  String get settingsThemeDark => '深色模式';

  @override
  String get settingsLanguageLabel => '界面语言';

  @override
  String get settingsLanguageSystem => '跟随系统';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageZh => '简体中文';

  @override
  String get settingsDefaultCurrencyLabel => '默认主币种';

  @override
  String get settingsExchangeRatesLabel => '离线参考汇率';

  @override
  String get settingsAppLockLabel => '生物识别 / 设备锁';

  @override
  String get settingsAppLockSub => '打开小钱兜时验证指纹、面容或设备密码';

  @override
  String get settingsPinLabel => '6 位应用密码 (PIN)';

  @override
  String get settingsPinStatusEnabled => '已设置';

  @override
  String get settingsPinStatusNotSet => '未设置';

  @override
  String get settingsPinActionSet => '设置密码';

  @override
  String get settingsPinActionChange => '修改密码';

  @override
  String get settingsPinInputLabel => '输入 6 位数字密码';

  @override
  String get settingsPinConfirmLabel => '再次确认 6 位密码';

  @override
  String get settingsPinMismatchError => '请输入两次一致的 6 位数字密码';

  @override
  String get settingsUserGuideLabel => '重新查看使用引导';

  @override
  String get settingsUserGuideSub => '随时重温 4 步小钱兜使用教程';

  @override
  String get settingsBackupExportLabel => '导出本地加密备份';

  @override
  String get settingsBackupExportSub => '生成口令加密的数据库与票据原件归档包';

  @override
  String get settingsBackupRestoreLabel => '恢复加密备份';

  @override
  String get settingsBackupRestoreSub => '从本地备份包恢复全部报销与订阅记录';

  @override
  String get settingsNotificationStatusLabel => '通知与精准闹钟自检';

  @override
  String get settingsPrivacyStatement => '默认 100% 离线优先，您的账本与发票原件仅存于本机应用加密沙箱中。';

  @override
  String get settingsVersionLabel => '当前版本';

  @override
  String get errorSummaryTitle => '请先修正以下问题';

  @override
  String get errorAmountRequired => '请输入大于 0 的金额';

  @override
  String get errorProjectRequired => '请选择或新建一个报销项目';

  @override
  String get errorDateRequired => '请选择消费日期';

  @override
  String get errorNameRequired => '请输入名称';

  @override
  String get errorCustomDaysInvalid => '请输入 1 到 3650 之间的周期天数';

  @override
  String get errorDatabaseLoad => '无法打开本地加密数据库';

  @override
  String get errorStorageFull => '手机本地存储空间不足，无法完成导出';

  @override
  String get errorUnexpected => '发生未知错误，请稍后重试。';

  @override
  String get errorNotificationSchedule => '部分订阅提醒注册失败，请检查权限后重试';

  @override
  String get onboardingSkip => '跳过';

  @override
  String get onboardingNext => '下一步';

  @override
  String get onboardingBack => '上一步';

  @override
  String get onboardingGetStarted => '开始使用';

  @override
  String get onboardingDoneReplay => '返回设置';

  @override
  String onboardingStepProgress(int current, int total) {
    return '第 $current / $total 步';
  }

  @override
  String onboardingA11yPageIndicator(int current, int total) {
    return '引导教程第 $current 页，共 $total 页';
  }

  @override
  String get onboardingSlide1Badge => '纯本地隐私保护';

  @override
  String get onboardingSlide1Title => '守住每一笔钱 · 100% 本地加密';

  @override
  String get onboardingSlide1Body => '集中守护每一笔垫付报销与固定续费，离线即可完整使用，账本数据始终留在您的手机里。';

  @override
  String get onboardingSlide1Bullet1 => '本机 SQLCipher 加密沙箱保护账本数据与全部发票原件';

  @override
  String get onboardingSlide1Bullet2 => '零广告、零追踪、零任何金融导流模块';

  @override
  String get onboardingSlide1Bullet3 => '默认零云端上传，随时导出本机口令加密备份包';

  @override
  String get onboardingSlide2Badge => '端侧离线识别';

  @override
  String get onboardingSlide2Title => '3 秒极速录票 · 离线中英 OCR';

  @override
  String get onboardingSlide2Body => '拍照、相册截图或导入电子发票 PDF 秒速入账，更支持从微信或邮件直接分享文件进小钱兜。';

  @override
  String get onboardingSlide2Bullet1 => '支持拍照、相册、PDF 导入，以及从微信/邮件直接分享导入';

  @override
  String get onboardingSlide2Bullet2 => '端侧离线中英 OCR 自动提取金额、日期、商户与发票号码';

  @override
  String get onboardingSlide2Bullet3 => '琥珀色高亮标注待确认字段，1 秒快速核对即刻保存';

  @override
  String get onboardingSlide3Badge => '财务直出材料包';

  @override
  String get onboardingSlide3Title => '一键打包报销材料（PDF + Excel）';

  @override
  String get onboardingSlide3Body => '按出差或月份归集报销项目，全程追踪审批与到账进度，一键导出财务可直接审核的规范材料包。';

  @override
  String get onboardingSlide3Bullet1 => '清晰流转「草稿 → 待提交 → 审批中 → 已到账」全状态';

  @override
  String get onboardingSlide3Bullet2 => '截止日期临近预警与超 15 天未到账自动跟进提醒';

  @override
  String get onboardingSlide3Bullet3 => '生成含汇总封面的合并 A4 PDF 与带 SUM 公式的 Excel 明细表';

  @override
  String get onboardingSlide4Badge => '防扣款雷达';

  @override
  String get onboardingSlide4Title => '固定订阅防扣款雷达';

  @override
  String get onboardingSlide4Body => '告别忘记取消的会员与静默转正的免费试用，提前锁屏提醒并随手记下退订路径。';

  @override
  String get onboardingSlide4Bullet1 => '内置 18 个国内外常用订阅模板，一键快速建档';

  @override
  String get onboardingSlide4Bullet2 => '支持免费试用与扣款前多日组合提醒，提前预警防漏财';

  @override
  String get onboardingSlide4Bullet3 => '随手记录退订路径备忘；建议授予通知与精准闹钟权限以防漏报';

  @override
  String a11yUrgentCount(int count) {
    return '$count 条紧急财务提醒';
  }

  @override
  String get a11yQuickAddFab => '快速录入票据或订阅';

  @override
  String get navLedger => '记账';

  @override
  String get modeLedger => '日常记账';

  @override
  String get modeClaims => '往来账';

  @override
  String get modeLedgerShort => '记账';

  @override
  String get modeClaimsShort => '往来';

  @override
  String get modeDefaultSettingTitle => '默认工作模式';

  @override
  String get modeDefaultSettingSubtitle => '设置第 2 个标签页默认进入的模式（总览始终同时展示两者）';

  @override
  String get modeLedgerFirstTitle => '日常记账优先';

  @override
  String get modeLedgerFirstDesc => '适合日常高频记账、预算控费与固定订阅对账';

  @override
  String get modeClaimsFirstTitle => '往来账优先';

  @override
  String get modeClaimsFirstDesc => '适合高频出差垫付、发票 OCR 识别与一键导出报销包';

  @override
  String modeSwitchedHint(String mode) {
    return '已切换至$mode';
  }

  @override
  String get a11yModeSwitcher => '切换日常记账与往来账模式';

  @override
  String get ledgerTitle => '日常记账';

  @override
  String get ledgerTypeExpense => '支出';

  @override
  String get ledgerTypeIncome => '收入';

  @override
  String get ledgerViewTimeline => '明细';

  @override
  String get ledgerViewCharts => '图表';

  @override
  String get ledgerPersonalSpend => '个人净支出';

  @override
  String get ledgerTotalIncome => '总收入';

  @override
  String get ledgerNetBalance => '月结余';

  @override
  String get ledgerReimbursableExcluded => '已剔除垫付';

  @override
  String ledgerReimbursableExcludedDetail(String amount) {
    return '已排除公司垫付 $amount（不计入个人支出）';
  }

  @override
  String ledgerDayExpenseSummary(String amount) {
    return '支 $amount';
  }

  @override
  String ledgerDayIncomeSummary(String amount) {
    return '收 $amount';
  }

  @override
  String get ledgerFilterSubscription => '订阅关联';

  @override
  String get ledgerFilterReimbursable => '可报销';

  @override
  String get ledgerFilterAllAccounts => '全部账户';

  @override
  String get ledgerQuickAddTitle => '快速记账';

  @override
  String get ledgerQuickAddSub => '自带计算器键盘，3 秒极速记一笔';

  @override
  String get ledgerEditTitle => '编辑账单';

  @override
  String get ledgerNoteHint => '写点备注...';

  @override
  String get ledgerQuickScenarios => '快捷场景';

  @override
  String get ledgerScenarioBreakfast => '早餐';

  @override
  String get ledgerScenarioLunch => '午餐';

  @override
  String get ledgerScenarioCoffee => '咖啡';

  @override
  String get ledgerScenarioTaxi => '打车';

  @override
  String get ledgerScenarioSubway => '地铁';

  @override
  String get ledgerScenarioDelivery => '外卖';

  @override
  String get ledgerScenarioGrocery => '超市';

  @override
  String get ledgerToggleReimbursable => '公司垫付 · 同步报销';

  @override
  String get ledgerToggleMakeSub => '设为固定订阅';

  @override
  String get ledgerSaveAndNext => '再记一笔';

  @override
  String ledgerSavedToast(String amount) {
    return '已记一笔 $amount';
  }

  @override
  String ledgerDeletedToast(String amount) {
    return '已删除账单（$amount）';
  }

  @override
  String get ledgerActionPromoteClaim => '一键转报销';

  @override
  String get ledgerActionViewClaim => '查看关联报销单';

  @override
  String get ledgerActionMakeSub => '设为固定订阅';

  @override
  String get ledgerActionViewSub => '查看关联订阅';

  @override
  String get ledgerBadgeReimbursablePending => '可报销';

  @override
  String get ledgerBadgeReimbursableLinked => '已转报销';

  @override
  String get ledgerBadgeFromLedger => '来自记账';

  @override
  String get ledgerEmptyTitle => '本月还没有记账记录';

  @override
  String get ledgerEmptyBody => '点击右下角「+」，用内置计算器 3 秒记下第一笔收支。';

  @override
  String get ledgerEmptyCta => '记第一笔账';

  @override
  String get ledgerCalcClear => '清零';

  @override
  String get ledgerCalcBackspace => '退格';

  @override
  String get ledgerCalcEvaluate => '计算结果';

  @override
  String get ledgerCalcDone => '完成';

  @override
  String get ledgerCalcErrorPositive => '计算结果须大于 0';

  @override
  String get ledgerCalcErrorOverflow => '金额超出上限';

  @override
  String get ledgerCatFood => '餐饮';

  @override
  String get ledgerCatTransport => '交通';

  @override
  String get ledgerCatShopping => '购物';

  @override
  String get ledgerCatHousing => '住房';

  @override
  String get ledgerCatUtilities => '水电通讯';

  @override
  String get ledgerCatEntertainment => '娱乐';

  @override
  String get ledgerCatHealth => '医疗';

  @override
  String get ledgerCatTelecom => '通讯';

  @override
  String get ledgerCatClothing => '服饰';

  @override
  String get ledgerCatTravel => '差旅';

  @override
  String get ledgerCatEducation => '学习';

  @override
  String get ledgerCatSocial => '人情';

  @override
  String get ledgerCatSubscription => '订阅';

  @override
  String get ledgerCatOtherExpense => '其他';

  @override
  String get ledgerCatSalary => '工资';

  @override
  String get ledgerCatBonus => '奖金';

  @override
  String get ledgerCatReimbursement => '报销回款';

  @override
  String get ledgerCatReimbursementIn => '报销回款';

  @override
  String get ledgerCatInvestment => '理财';

  @override
  String get ledgerCatPartTime => '副业';

  @override
  String get ledgerCatSideIncome => '副业';

  @override
  String get ledgerCatOtherIncome => '其他收入';

  @override
  String get ledgerAccountWechat => '微信';

  @override
  String get ledgerAccountAlipay => '支付宝';

  @override
  String get ledgerAccountBankCard => '银行卡';

  @override
  String get ledgerAccountCreditCard => '信用卡';

  @override
  String get ledgerAccountCash => '现金';

  @override
  String get ledgerAccountOther => '其他';

  @override
  String get budgetSettingTitle => '月度总预算';

  @override
  String get budgetNotSet => '未设置';

  @override
  String get budgetSheetTitle => '设置月度预算';

  @override
  String get budgetSheetSubtitle => '实时跟踪本月个人支出进度，并自动测算「日均可用额度」。';

  @override
  String get budgetAmountLabel => '每月预算上限';

  @override
  String get budgetPresetsLabel => '常用档位';

  @override
  String get budgetExcludeReimbursable => '公司垫付报销不计入个人预算';

  @override
  String budgetRemainingSummary(String amount, String percent) {
    return '预算剩余 $amount（已用 $percent%）';
  }

  @override
  String budgetOverSummary(String amount) {
    return '本月已超支 $amount';
  }

  @override
  String budgetDailySafeSpend(String amount) {
    return '日均可用 $amount/天';
  }

  @override
  String budgetDailySafePreview(int days, String amount) {
    return '本月剩余 $days 天 · 日均可用 $amount/天';
  }

  @override
  String get budgetSetupPrompt => '设置月度预算，解锁「日均可用额度」';

  @override
  String get budgetClearAction => '清除预算';

  @override
  String budgetSavedToast(String amount) {
    return '月度预算已更新为 $amount';
  }

  @override
  String get chartAnalyticsTitle => '收支图表分析';

  @override
  String get chartExpenseBreakdown => '支出构成';

  @override
  String get chartIncomeBreakdown => '收入构成';

  @override
  String get chartDailyTrendTitle => '每日消费趋势';

  @override
  String get chartSevenDayTitle => '近 7 天消费趋势 · Top 分类';

  @override
  String get chartViewAll => '查看图表';

  @override
  String chartDailyAverage(String amount) {
    return '日均 $amount';
  }

  @override
  String chartDayTooltip(String date, String amount, int count) {
    return '$date · $amount · $count 笔';
  }

  @override
  String get chartFixedVsFlexibleTitle => '固定订阅 vs 日常消费';

  @override
  String chartFixedSubShare(String percent, String amount) {
    return '固定订阅 $percent%（$amount）';
  }

  @override
  String chartFlexibleSpendShare(String percent, String amount) {
    return '日常消费 $percent%（$amount）';
  }

  @override
  String chartCategoryCount(int count) {
    return '$count 笔';
  }

  @override
  String get chartEmptyState => '记下本月收支后，即可自动生成分类环形图与每日趋势柱图。';

  @override
  String a11yDonutSlice(String category, String amount, String percent) {
    return '$category，$amount，占比 $percent%';
  }

  @override
  String a11yDailyBar(String date, String amount) {
    return '$date 消费 $amount';
  }

  @override
  String subLedgerDueBannerTitle(int count) {
    return '$count 笔到期订阅待记入账本';
  }

  @override
  String subLedgerDueBannerSub(String summary, String total) {
    return '$summary · 共 $total';
  }

  @override
  String get subLedgerSyncAllCta => '一键入账';

  @override
  String get subLedgerLogAndAdvance => '已扣款 · 记入账本';

  @override
  String get subLedgerAdvanceOnly => '仅推进周期（不记账）';

  @override
  String get subLedgerAlreadyLogged => '本期已入账';

  @override
  String get subLedgerLinkedBadge => '订阅关联';

  @override
  String subLedgerLoggedToast(String amount) {
    return '已记入账本 $amount 并更新下次扣款日';
  }

  @override
  String get subLedgerViewInLedger => '查看账本';

  @override
  String get subLedgerHistoryTitle => '已入账历史';

  @override
  String subLedgerHistorySummary(int count, String total) {
    return '累计 $count 笔 · $total';
  }

  @override
  String get subLedgerHistoryEmpty => '尚无入账记录，点击「已扣款 · 记入账本」即可自动关联账单。';

  @override
  String subLedgerSpendRatioPill(String percent) {
    return '占本月支出 $percent%';
  }

  @override
  String subLedgerCycleTag(String date) {
    return '周期 $date';
  }

  @override
  String get dashboardRecentActivity => '最近动态';

  @override
  String get dashboardViewLedger => '查看账本';

  @override
  String get dashboardRecentEmpty => '最新的日常账单与报销进度都会实时汇总在这里。';

  @override
  String get settingsGroupWorkspace => '账本与预算';

  @override
  String get settingsGroupAppearance => '外观与语言';

  @override
  String get settingsGroupSecurity => '安全与本地备份';

  @override
  String get settingsGroupSystem => '提醒与帮助';

  @override
  String get a11yQuickEntryLedger => '快速记一笔日常账单';

  @override
  String get billImportTitle => '一键导入账单';

  @override
  String get billImportSubtitle => '支持微信、支付宝及各大银行账单';

  @override
  String get billImportEntryAction => '导入账单';

  @override
  String get billImportQuickCaptureTitle => '一键导入微信/支付宝/银行账单';

  @override
  String get billImportQuickCaptureSub => '离线自动识别 CSV / XLSX / PDF 并智能去重';

  @override
  String get billImportSettingsTitle => '账单导入与批次管理';

  @override
  String billImportSettingsSub(int count) {
    return '本地已记录 $count 个导入批次';
  }

  @override
  String get billImportPickFileCta => '选择账单文件 (.csv / .xlsx / .pdf)';

  @override
  String get billImportPickAnotherCta => '重新选择文件';

  @override
  String get billImportOfflineBadge => '100% 本地离线解析，账单文件绝不上传云端';

  @override
  String get billImportGuideTitle => '如何导出微信 / 支付宝 / 银行账单？';

  @override
  String get billImportGuideWechatTitle => '微信支付';

  @override
  String get billImportGuideWechatSteps =>
      '微信 → 我 → 服务 → 钱包 → 账单 → 右上角「常见问题」→ 下载账单 → 用于个人对账 → 用「微信支付」服务号推送的密码解压邮件中的压缩包。';

  @override
  String get billImportGuideAlipayTitle => '支付宝';

  @override
  String get billImportGuideAlipaySteps =>
      '支付宝 → 我的 → 账单 → 右上角「...」→ 开具交易流水证明 → 用于个人对账 → 用支付宝消息通知中的密码解压邮件中的压缩包。';

  @override
  String get billImportGuideBankTitle => '银行卡与信用卡流水';

  @override
  String get billImportGuideBankSteps =>
      '在招行、工行、建行、农行、中行、交行、成都银行等手机银行或网银导出 CSV / XLSX / PDF 明细；支持多页 PDF 离线识别及 GBK / UTF-8 自动解码。';

  @override
  String get billImportGuideZipTip => '提示：邮箱收到的 .zip 请先用微信/支付宝推送的密码解压为 .csv 或 .xlsx 再选择导入。';

  @override
  String get billImportSourceWechat => '微信支付';

  @override
  String get billImportSourceAlipay => '支付宝';

  @override
  String get billImportSourceCmb => '招商银行';

  @override
  String get billImportSourceIcbc => '工商银行';

  @override
  String get billImportSourceCcb => '建设银行';

  @override
  String get billImportSourceAbc => '农业银行';

  @override
  String get billImportSourceBoc => '中国银行';

  @override
  String get billImportSourceBocom => '交通银行';

  @override
  String get billImportSourceBankGeneric => '银行账单';

  @override
  String billImportTabReady(int count) {
    return '待导入 ($count)';
  }

  @override
  String billImportTabDuplicate(int count) {
    return '重复 ($count)';
  }

  @override
  String billImportTabSkipped(int count) {
    return '已跳过 ($count)';
  }

  @override
  String get billImportSelectAll => '全选';

  @override
  String get billImportDeselectAll => '取消全选';

  @override
  String get billImportFilterNeedsReview => '仅看需确认';

  @override
  String get billImportEmptyTab => '当前分组暂无记录';

  @override
  String billImportCommitCta(int count) {
    return '一键导入 $count 笔';
  }

  @override
  String billImportSelectedSummary(int count, String expense) {
    return '已选 $count 笔 · 支出 $expense';
  }

  @override
  String get billImportPreviewExpense => '待导入支出';

  @override
  String get billImportPreviewIncome => '待导入收入';

  @override
  String billImportDateRange(String start, String end) {
    return '$start ~ $end';
  }

  @override
  String billImportRowMeta(String date, String account) {
    return '$date · $account';
  }

  @override
  String get billImportEditCategoryTitle => '调整分类';

  @override
  String get billImportParsing => '正在本地离线解析账单...';

  @override
  String billImportParsingPdfProgress(int current, int total) {
    return '正在离线识别第 $current / $total 页…';
  }

  @override
  String billImportParsingPdfPage(int current) {
    return '正在离线识别第 $current 页…';
  }

  @override
  String get billImportImporting => '正在导入账单流水...';

  @override
  String get billImportSkipNeutral => '中性交易 / 不计收支';

  @override
  String get billImportSkipInternal => '内部转账 / 信用卡还款';

  @override
  String get billImportSkipRefundedClosed => '已全额退款或交易关闭';

  @override
  String get billImportSkipRefundRow => '退款入账行';

  @override
  String get billImportSkipInvalid => '日期无效或金额为零';

  @override
  String get billImportDupExactId => '已导入过（精确交易单号重复）';

  @override
  String get billImportDupFingerprint => '已导入过（同笔流水指纹匹配）';

  @override
  String get billImportDupInFile => '文件内重复记录';

  @override
  String billImportDupCrossSource(String source) {
    return '疑似与$source账单重复（同额跨渠道扣款）';
  }

  @override
  String get billImportDupManualMatch => '疑似与已有手动记账重复';

  @override
  String get billImportWarnPartialRefund => '已自动扣减部分退款';

  @override
  String get billImportWarnFallbackCurrency => '已按默认币种解析';

  @override
  String get billImportWarnCreditCardSign => '已按信用卡正负号解析';

  @override
  String get billImportSummaryTitle => '账单导入完成';

  @override
  String billImportSummaryStats(int imported, int skipped, int duplicates) {
    return '已导入 $imported 笔 · 跳过 $skipped 笔 · 去重 $duplicates 笔';
  }

  @override
  String get billImportViewLedgerCta => '查看记账流水';

  @override
  String get billImportUndoBatchCta => '撤回本次导入';

  @override
  String get billImportUndoConfirmTitle => '确认撤回整批导入？';

  @override
  String billImportUndoConfirmBody(int count, String filename) {
    return '将删除来自「$filename」的全部 $count 笔导入流水，已关联的报销项目与订阅不受影响。';
  }

  @override
  String billImportUndoSuccessToast(int count) {
    return '已撤回 $count 笔导入流水';
  }

  @override
  String billImportLatentSubTitle(int count) {
    return '发现 $count 个疑似自动续费';
  }

  @override
  String get billImportLatentSubSub => '从账单中识别出规律扣款，可一键加入订阅雷达防扣费';

  @override
  String billImportLatentSubMeta(int months, int day, String amount) {
    return '已扣 $months 期 · 每月$day日 · $amount';
  }

  @override
  String get billImportLatentSubAddCta => '加入订阅雷达';

  @override
  String get billImportLatentSubAdded => '已加入';

  @override
  String get billImportHistoryTitle => '账单导入历史';

  @override
  String get billImportHistoryTooltip => '批次记录';

  @override
  String get billImportRecentBatches => '最近导入批次';

  @override
  String get billImportHistoryEmpty => '暂无账单导入记录，支持一键导入微信、支付宝或银行卡 CSV / XLSX / PDF 账单。';

  @override
  String get billImportHistoryUndoAction => '撤回整批导入';

  @override
  String billImportHistoryBatchStats(int imported, int skipped, int duplicates) {
    return '导入 $imported 笔 · 跳过 $skipped 笔 · 去重 $duplicates 笔';
  }

  @override
  String get billImportManualMapTitle => '手动映射账单列';

  @override
  String get billImportManualMapSub => '未匹配到预设银行模板，请指定日期列与金额列后继续解析。';

  @override
  String get billImportManualMapHeaderRow => '表头所在行';

  @override
  String get billImportManualMapDateCol => '日期列';

  @override
  String get billImportManualMapAmountModeSingle => '单列金额（正负号）';

  @override
  String get billImportManualMapAmountModeSplit => '支出 / 收入分列';

  @override
  String get billImportManualMapAmountCol => '金额列';

  @override
  String get billImportManualMapDebitCol => '支出 / 借方列';

  @override
  String get billImportManualMapCreditCol => '收入 / 贷方列';

  @override
  String get billImportManualMapMerchantCol => '商户 / 摘要列';

  @override
  String get billImportManualMapNotesCol => '备注列（选填）';

  @override
  String get billImportManualMapCurrencyCol => '币种列（选填）';

  @override
  String get billImportManualMapPreviewSample => '数据样本预览';

  @override
  String get billImportManualMapNone => '不映射';

  @override
  String get billImportManualMapCreditCardSign => '正数代表消费支出（信用卡账单）';

  @override
  String get billImportManualMapApplyCta => '应用并重新解析';

  @override
  String get billImportErrZipArchive => '请先解压 .zip 压缩包（密码请在微信支付/支付宝消息中查看），再选择其中的 .csv 或 .xlsx 文件。';

  @override
  String get billImportErrLegacyXls =>
      '暂不支持旧版 .xls 或加密表格，请先在 Excel / WPS 中另存为无密码 .xlsx 或 .csv 后导入。';

  @override
  String get billImportErrCorrupted => '无法读取该账单文件，请确认文件未损坏且为标准 CSV / XLSX 或无密码 PDF 格式。';

  @override
  String get billImportErrEmpty => '该文件中未找到可导入的账单明细。';

  @override
  String get billImportErrTooLarge => '文件超出单次导入上限（20 MB / 5 万行），请按季度或年度分段导出。';

  @override
  String get billImportErrUnsupported => '不支持的文件格式，请选择 .csv、.xlsx 或 .pdf 账单文件。';

  @override
  String get billImportErrUnrecognizedHeaders => '未能自动识别表头，请手动映射账单列。';

  @override
  String get billImportErrBatchNotFound => '该导入批次不存在或已被撤回。';

  @override
  String get radarCalendarTabLabel => '日历';

  @override
  String get radarCalendarLegendNoSpend => '零消费';

  @override
  String get radarCalendarLegendSafeDay => '预算达标';

  @override
  String get radarCalendarLegendOverPace => '超出日均';

  @override
  String get radarCalendarLegendSubDue => '订阅扣款';

  @override
  String get radarCalendarLegendClaim => '报销节点';

  @override
  String get radarCalendarWeekdayMon => '一';

  @override
  String get radarCalendarWeekdayTue => '二';

  @override
  String get radarCalendarWeekdayWed => '三';

  @override
  String get radarCalendarWeekdayThu => '四';

  @override
  String get radarCalendarWeekdayFri => '五';

  @override
  String get radarCalendarWeekdaySat => '六';

  @override
  String get radarCalendarWeekdaySun => '日';

  @override
  String radarCalendarSafeDaysPill(int count) {
    return '本月达标 $count 天';
  }

  @override
  String radarCalendarNoSpendDaysPill(int count) {
    return '零消费 $count 天';
  }

  @override
  String radarCalendarStreakPill(int days) {
    return '连续达标 $days 天';
  }

  @override
  String radarCalendarDailyPaceHint(String amount) {
    return '日均基线 $amount';
  }

  @override
  String get radarCalendarTodayBadge => '今天';

  @override
  String radarCalendarDaySheetTitle(String date) {
    return '$date 收支明细';
  }

  @override
  String get radarCalendarDayExpenseLabel => '支出';

  @override
  String get radarCalendarDayIncomeLabel => '收入';

  @override
  String get radarCalendarDayNetLabel => '个人净支出';

  @override
  String get radarCalendarDayEmptyTitle => '这一天还没有记录';

  @override
  String get radarCalendarDayEmptySub => '点击下方按钮，可快速补记当天账单。';

  @override
  String get radarCalendarBackfillCta => '补记当天';

  @override
  String get radarCalendarMarkerSubLabel => '订阅扣款';

  @override
  String get radarCalendarMarkerClaimLabel => '报销节点';

  @override
  String get radarCalendarSubEventsHeader => '当日订阅扣款';

  @override
  String get radarCalendarClaimEventsHeader => '当日报销节点';

  @override
  String radarCalendarTransactionsHeader(int count) {
    return '当日账单（$count 笔）';
  }

  @override
  String get radarCalendarClaimEventDeadline => '报销截止日';

  @override
  String get radarCalendarClaimEventReimbursed => '已回款到账';

  @override
  String get radarCalendarSubEventLogged => '已入账';

  @override
  String get radarCalendarSubEventScheduled => '待扣款';

  @override
  String get radarCalendarSubEventTrial => '试用结束';

  @override
  String a11yRadarCalendarCell(String date, String expense, String income) {
    return '$date，支出 $expense，收入 $income';
  }

  @override
  String get shieldTitle => '月度目标';

  @override
  String get shieldSubtitle => '累计为你守住';

  @override
  String get shieldHeroCaption => '基于本地报销回款、拦截订阅与预算结余自动统计';

  @override
  String get shieldBreakdownClaims => '已追回报销';

  @override
  String get shieldBreakdownSubs => '拦截订阅年省';

  @override
  String get shieldBreakdownBudget => '本月预算结余';

  @override
  String get shieldEntryCta => '查看战果与小票';

  @override
  String get shieldMonthlyReceiptCta => '生成本月小票';

  @override
  String get shieldEmptyHint => '记账、取消无用续费或标记报销已回款，护财战果将自动累计。';

  @override
  String shieldBadgesSectionTitle(int unlocked, int total) {
    return '护财勋章（$unlocked/$total）';
  }

  @override
  String get shieldBadgeUnlocked => '已解锁';

  @override
  String get shieldBadgeLocked => '未解锁';

  @override
  String shieldBadgeProgress(int current, int target) {
    return '$current/$target';
  }

  @override
  String get shieldBadgeTrialSlayerTitle => '试用斩杀者';

  @override
  String get shieldBadgeTrialSlayerDesc => '成功拦截至少 1 个免费试用转付费';

  @override
  String get shieldBadgeGhostHunterTitle => '幽灵续费猎人';

  @override
  String get shieldBadgeGhostHunterDesc => '取消至少 1 个不需要的自动续费';

  @override
  String get shieldBadgeOnTimeClaimerTitle => '零逾期报销官';

  @override
  String get shieldBadgeOnTimeClaimerDesc => '完成至少 1 个报销项目并标记已回款';

  @override
  String get shieldBadgeSevenDayGuardianTitle => '7日守财达人';

  @override
  String get shieldBadgeSevenDayGuardianDesc => '达成连续 7 天日均消费不超标';

  @override
  String get shieldBadgeBillDetectiveTitle => '账单侦探';

  @override
  String get shieldBadgeBillDetectiveDesc => '完成至少 1 次微信、支付宝或银行账单导入';

  @override
  String get shieldBadgeLedgerStarterTitle => '记账先锋';

  @override
  String get shieldBadgeLedgerStarterDesc => '累计记录至少 10 笔收支流水';

  @override
  String get shieldGradeMaster => 'S · 守财大师';

  @override
  String get shieldGradeSteady => 'A · 稳健护财';

  @override
  String get shieldGradeAlert => 'B · 持续跟进';

  @override
  String get shieldGradeStarter => 'C · 护财起步';

  @override
  String get receiptCardTitle => '本月护财小票';

  @override
  String get receiptCardStoreHeader => 'COINPOUCH · 本地加密护财凭证';

  @override
  String receiptCardPeriodLabel(String period) {
    return '结算月份 $period';
  }

  @override
  String get receiptCardMaskToggle => '隐藏金额';

  @override
  String get receiptCardMaskedValue => '••••';

  @override
  String get receiptCardRowPersonalNet => '个人净支出';

  @override
  String get receiptCardRowTotalIncome => '总收入';

  @override
  String get receiptCardRowClaimsRecovered => '已追回报销';

  @override
  String get receiptCardRowSubsSaved => '拦截订阅省下';

  @override
  String get receiptCardRowSafeDays => '守财达标天数';

  @override
  String receiptCardSafeDaysValue(int safe, int total) {
    return '$safe/$total 天';
  }

  @override
  String get receiptCardRowTopCategory => '最大消费分类';

  @override
  String get receiptCardTopCategoryNone => '暂无支出';

  @override
  String get receiptCardRowGrade => '护财评级';

  @override
  String get receiptCardTotalRescuedLabel => '护财战果合计';

  @override
  String get receiptCardFooterMotto => '数据 100% 留存本机 · 守住每一分辛苦钱';

  @override
  String get receiptCardShareCta => '分享小票图片';

  @override
  String get receiptCardSharingCta => '正在生成小票...';

  @override
  String receiptCardShareSubject(String period) {
    return '小钱兜月度护财小票（$period）';
  }

  @override
  String get receiptCardShareError => '保存失败，请稍后重试。';

  @override
  String get receiptCardEmptyNote => '本月记账后，小票将自动汇总你的消费与护财战果。';

  @override
  String claimReimbursedCelebration(String amount) {
    return '已追回 $amount！太棒了';
  }

  @override
  String get claimReimbursedCelebrationSub => '已计入你的护财战果盾';

  @override
  String get settingsShieldEntryTitle => '月度目标与小票';

  @override
  String get settingsShieldEntrySub => '追踪本月累计目标、进度条与月度热敏小票';

  @override
  String settingsVersionValue(String version, String build) {
    return 'v$version（Build $build）';
  }

  @override
  String get dashboardShieldBannerAction => '查看';

  @override
  String get ledgerSavedChip => '已记账';

  @override
  String get piggyTitle => '存钱罐';

  @override
  String get piggySubtitle => '每一笔自动攒，看得见的安心';

  @override
  String get piggyTotalSaved => '累计存钱罐余额';

  @override
  String piggyJarCount(int count) {
    return '$count 个存钱罐';
  }

  @override
  String get piggyNewJar => '新建存钱罐';

  @override
  String get piggyEditJar => '编辑存钱罐';

  @override
  String get piggyJarNameLabel => '存钱罐名称';

  @override
  String get piggyJarNameHint => '如：攒钱去旅行、私房钱';

  @override
  String get piggyJarTargetLabel => '目标金额（选填）';

  @override
  String get piggyDepositAction => '存一笔';

  @override
  String get piggySpendAction => '用一笔';

  @override
  String get piggyWithdrawAction => '取出';

  @override
  String get piggyAlsoLogExpense => '同步记入日常支出';

  @override
  String get piggyBalanceLabel => '当前余额';

  @override
  String get piggyGoalReached => '已达成目标 🎉';

  @override
  String piggyGoalProgress(int percent) {
    return '目标进度 $percent%';
  }

  @override
  String get piggyNoGoalSet => '自由攒钱中';

  @override
  String get piggyHistoryTitle => '存取记录';

  @override
  String get piggyEmptyTitle => '还没有存钱罐';

  @override
  String get piggyEmptyDesc => '新建一个存钱罐，或直接导入支付宝/银行账单自动识别「小荷包」攒钱记录';

  @override
  String get piggyDepositTitle => '存入存钱罐';

  @override
  String get piggySpendTitle => '从存钱罐花钱';

  @override
  String get piggyWithdrawTitle => '从存钱罐取出';

  @override
  String get piggyAmountLabel => '金额';

  @override
  String get piggyNoteLabel => '备注（选填）';

  @override
  String get piggyCategoryLabel => '消费分类';

  @override
  String piggyDepositSuccess(String amount, String jar) {
    return '已存入 $amount 到「$jar」';
  }

  @override
  String piggySpendSuccess(String amount, String jar) {
    return '已从「$jar」支出 $amount';
  }

  @override
  String piggyWithdrawSuccess(String amount, String jar) {
    return '已从「$jar」取出 $amount';
  }

  @override
  String get piggyInsufficientBalance => '存钱罐余额不足';

  @override
  String get piggyDeleteJar => '删除存钱罐';

  @override
  String piggyDeleteJarConfirm(String jar) {
    return '删除「$jar」将同时移除其存取流水，确定继续？';
  }

  @override
  String get piggyKindDeposit => '存入';

  @override
  String get piggyKindSpend => '消费';

  @override
  String get piggyKindWithdraw => '取出';

  @override
  String get piggyDefaultJarName => '默认存钱罐';

  @override
  String piggyBillDetectedBanner(int count, int deposits, int outflows) {
    return '自动识别存钱罐记录 $count 笔（存入 $deposits · 消费/转出 $outflows）';
  }

  @override
  String get piggyBadgeTag => '存钱罐';

  @override
  String get piggyQuickEntryTitle => '存钱罐';

  @override
  String get piggyQuickEntrySub => '管理小荷包与心愿攒钱进度';

  @override
  String get freeRecordTitle => '随心记';

  @override
  String get freeRecordSubtitle => '输金额或「午饭 25」1秒记账';

  @override
  String get freeRecordInputHint => '如：咖啡 18.5 或直接输金额';

  @override
  String get freeRecordSubmit => '记一笔';

  @override
  String get freeRecordOpenCalculator => '打开计算器';

  @override
  String freeRecordQuickRecorded(String merchant, String amount) {
    return '已随心记：$merchant $amount';
  }

  @override
  String get freeRecordInvalidInput => '请输入包含有效金额的内容，如「午饭 25」';

  @override
  String get freeRecordEntrySub => '一秒速记支出或收入，无需多步跳转';

  @override
  String get flowCalendarTab => '流水日历';

  @override
  String get flowCalendarTitle => '流水日历';

  @override
  String get flowCalendarExpenseLegend => '支出 浅→深';

  @override
  String get flowCalendarIncomeLegend => '收入 浅→深';

  @override
  String get flowCalendarDayNet => '当日净收支';

  @override
  String get flowCalendarJumpAction => '流水日历';

  @override
  String get chartTapToExpandHint => '点击分类可展开当月明细';

  @override
  String chartItemCount(int count) {
    return '$count 笔';
  }

  @override
  String get chartNoCategoryItems => '该分类暂无明细';

  @override
  String ledgerExpandMoreTransactions(int count) {
    return '展开其余 $count 笔明细';
  }

  @override
  String get ledgerCollapseTransactions => '收起明细';

  @override
  String get ledgerCatTransfer => '转账';

  @override
  String get ledgerCatDaily => '生活日用';

  @override
  String get ledgerCatService => '服务';

  @override
  String get ledgerCatConsumption => '消费';

  @override
  String get ledgerCatRedPacket => '红包';

  @override
  String get ledgerCatInvestExpense => '投资';

  @override
  String get ledgerCatRepayment => '还款';

  @override
  String get ledgerCatBeauty => '美容';

  @override
  String get ledgerCatParenting => '亲子';

  @override
  String get ledgerCatPets => '宠物';

  @override
  String get freeRecordAccountLabel => '支付方式';

  @override
  String get freeRecordVoiceAction => '语音记账';

  @override
  String get freeRecordVoiceListening => '正在识别语音…';

  @override
  String get freeRecordVoiceUnavailable => '当前设备暂未开启系统语音识别，请直接输入或使用键盘语音输入';

  @override
  String freeRecordAutoClassifyPreview(String category) {
    return '自动归类：$category';
  }

  @override
  String freeRecordNoteFallback(String note) {
    return '备注：$note';
  }

  @override
  String get calcAddSubCategory => '添加';

  @override
  String get calcAddSubCategoryTitle => '添加小类';

  @override
  String get calcAddSubCategoryHint => '输入小类名称，如：夜宵';

  @override
  String get calcNoteHint => '点击填写备注';

  @override
  String get calcSaveAndNext => '再记一笔';

  @override
  String get calcSave => '保存';

  @override
  String get calcSelectSubCategory => '选择小类';

  @override
  String get navCenterAddCalculator => '记一笔';

  @override
  String get settlementFilterAll => '全部';

  @override
  String get settlementFilterReimburse => '报销';

  @override
  String get settlementFilterLend => '借出';

  @override
  String get settlementFilterBorrow => '待还';

  @override
  String get settlementFilterSettled => '已结清/归档';

  @override
  String get settlementNewAction => '记一笔往来';

  @override
  String get settlementNewTitle => '记一笔往来';

  @override
  String get settlementEditTitle => '编辑记录';

  @override
  String get settlementKindReimburse => '报销';

  @override
  String get settlementKindLend => '借出';

  @override
  String get settlementKindBorrow => '待还';

  @override
  String get settlementTitleLabel => '事由 / 用途';

  @override
  String get settlementTitleHint => '如：出差打车、借给好友';

  @override
  String get settlementCounterpartyLabel => '对象 / 姓名（选填）';

  @override
  String get settlementCounterpartyHint => '如：张三、公司财务';

  @override
  String get settlementAmountLabel => '金额';

  @override
  String get settlementDateLabel => '日期';

  @override
  String get settlementNotesLabel => '备注（选填）';

  @override
  String get settlementMarkSettled => '结清归档';

  @override
  String get settlementMarkReopen => '恢复未结清';

  @override
  String get settlementSettledToast => '已结清并归档';

  @override
  String settlementSavedToast(String title, String amount) {
    return '已记录：$title $amount';
  }

  @override
  String get settlementEmptyTitle => '暂无往来账记录';

  @override
  String get settlementEmptyBody => '把公司垫付、借给朋友或待还的款项记在这里，不混入日常收支';

  @override
  String get settlementPendingReimburse => '待报销';

  @override
  String get settlementPendingLend => '待收回';

  @override
  String get settlementPendingBorrow => '待还';

  @override
  String get settlementInvoicePacksAction => '发票报销包';

  @override
  String get settlementSectionTitle => '往来账';

  @override
  String get settlementSectionEmpty => '暂无待处理款项，点击记一笔';

  @override
  String get settlementExcludedHint => '不计入日常收支';

  @override
  String get quickCaptureSettlementTitle => '记一笔往来账';

  @override
  String get quickCaptureSettlementSub => '垫付报销、借出与待还，不计入日常账单';

  @override
  String get splashTagline => '兜住每一笔生活';

  @override
  String get voiceListeningSheetTitle => '正在听你说…';

  @override
  String get voiceListeningSheetHint => '试试说：「咖啡 18.5」或「打车 二十五元」';

  @override
  String get voiceListeningCancel => '取消';

  @override
  String get voiceListeningDone => '完成';

  @override
  String get voiceListeningRerecord => '重录';

  @override
  String get voiceListeningLoadingModel => '正在准备离线语音引擎…';

  @override
  String get voiceListeningLiveCaption => '已识别内容';

  @override
  String get voiceListeningNoSpeechYet => '请开始说话…';

  @override
  String get voiceGuideTitle => '语音记账开启指南';

  @override
  String get voiceGuideSubtitle => '开启麦克风与系统语音识别，或使用输入法语音输入';

  @override
  String get voiceGuideSubtitleOffline => '已内置 100% 离线中文语音识别，授予麦克风权限即可随说随记';

  @override
  String get voiceGuideStatusReady => '已就绪';

  @override
  String get voiceGuideStatusNeedPermission => '需开启麦克风';

  @override
  String get voiceGuideStatusKeyboardFallback => '支持键盘语音';

  @override
  String get voiceGuideStep1Title => '1. 授予麦克风权限';

  @override
  String get voiceGuideStep1Body => '点击下方「去系统设置」，在「权限管理」中允许「小钱兜」使用麦克风。';

  @override
  String get voiceGuideStep2Title => '2. 启用系统语音服务（国产机型）';

  @override
  String get voiceGuideStep2Body =>
      '在手机「设置 → 系统管理/更多设置 → 语言与输入法 → 语音输入」中开启系统语音识别（如 vivo 蓝心小V/语音服务）。';

  @override
  String get voiceGuideStep3Title => '3. 备选：一键键盘语音输入';

  @override
  String get voiceGuideStep3Body => '若系统限制第三方调用语音服务，点击「随心记」输入框后，直接点键盘上的麦克风图标说话即可自动转文字并智能归类！';

  @override
  String get voiceGuideOpenSettingsAction => '去系统设置开启';

  @override
  String get voiceGuideUseKeyboardAction => '直接用键盘语音输入';

  @override
  String get voicePermissionDeniedToast => '未获得麦克风权限，请按引导开启';

  @override
  String voiceAutoSavedToast(String merchant, String amount) {
    return '语音已记账：$merchant $amount';
  }

  @override
  String get voiceFilledNeedsAmountToast => '已填入语音文字，请补充金额后保存';

  @override
  String get settingsGroupQuickVoice => '记账与语音';

  @override
  String get settingsGroupAssets => '资产与往来';

  @override
  String get settingsDefaultAccountTitle => '默认支付方式';

  @override
  String get settingsDefaultAccountSub => '随心记与计算器默认选中的账户';

  @override
  String get settingsVoiceGuideTileTitle => '语音记账开启引导';

  @override
  String get settingsVoiceGuideTileSub => '查看麦克风权限状态与国产手机语音开启步骤';

  @override
  String get settingsSettlementsTileTitle => '往来账管理';

  @override
  String get settingsSettlementsTileSub => '管理公司垫付、借出与待还记录（不计入日常支出）';

  @override
  String get settingsBackupDescV5 => '包含记账、自定义小类、存钱罐、往来账、订阅与票据原件';

  @override
  String get settlementHeroNetReceivable => '净待收回';

  @override
  String get settlementHeroReceivableTotal => '待收合计';

  @override
  String get settlementQuickReimburse => '记报销';

  @override
  String get settlementQuickLend => '记借出';

  @override
  String get settlementQuickBorrow => '记待还';

  @override
  String get claimsQuickCaptureAction => '快捷记录';

  @override
  String settlementCardCount(int count) {
    return '$count 笔';
  }

  @override
  String get settlementRecordRepayment => '记一笔还款';

  @override
  String get settlementRecordCollection => '记一笔收款';

  @override
  String get settlementPartialAction => '部分到账';

  @override
  String get settlementPartiallySettledBadge => '部分已结';

  @override
  String settlementSettledProgressLabel(String settled, String total, String remaining) {
    return '已结 $settled / 共 $total · 剩 $remaining';
  }

  @override
  String get settlementPaidAmountLabel => '已还/已收金额';

  @override
  String get settlementRemainingLabel => '剩余未结';

  @override
  String get settlementThisPaymentLabel => '本次金额';

  @override
  String get settlementTabPartialRecord => '分次记录';

  @override
  String get settlementTabAdjustAmount => '实时改额';

  @override
  String settlementPreviewRemaining(String amount) {
    return '操作后剩余 $amount';
  }

  @override
  String get settlementPreviewAutoSettle => '操作后自动结清';

  @override
  String get settlementAdjustTotalLabel => '调整总金额';

  @override
  String get settlementAdjustSettledLabel => '调整已还/已收金额';

  @override
  String get settlementPaymentsHistoryTitle => '还款/收款明细';

  @override
  String get settlementPaymentsEmpty => '暂无分次记录，支持随时分笔更新';

  @override
  String get settlementErrorExceedsRemaining => '本次金额不能大于剩余未结金额';

  @override
  String get settlementErrorSettledExceedsTotal => '已结金额不能大于总金额';

  @override
  String settlementPaymentSavedToast(String amount) {
    return '已记录 $amount';
  }

  @override
  String get settlementPaymentDeletedToast => '已撤回该笔记录';

  @override
  String get settlementAdjustedToast => '金额已实时更新';

  @override
  String get settlementQuickPayAll => '全部结清';

  @override
  String get settlementQuickPayHalf => '50%';

  @override
  String get settlementQuickPayQuarter => '25%';

  @override
  String get settlementSettleActionShort => '结清';

  @override
  String appLockLockedOutSeconds(int seconds) {
    return '尝试次数过多，请在 $seconds 秒后重试';
  }

  @override
  String appLockLockedOutMinutes(int minutes) {
    return '尝试次数过多，请在 $minutes 分钟后重试';
  }

  @override
  String get permissionStatusGranted => '已授权';

  @override
  String get permissionStatusDenied => '未授权';

  @override
  String get permissionItemNotifications => '通知提醒';

  @override
  String get permissionItemExactAlarm => '精准闹钟';

  @override
  String get permissionItemMicrophone => '麦克风（语音记账）';

  @override
  String get permissionItemCamera => '相机（拍票据）';

  @override
  String get permissionActionAuthorize => '去授权';

  @override
  String get permissionActionOpenSettings => '系统设置';

  @override
  String get permissionStatusCardTitle => '系统权限状态';

  @override
  String get permissionStatusCardSub => '授权后立即刷新；从系统设置返回后自动重新检查';

  @override
  String get settingsPlaintextExportLabel => '导出明文数据';

  @override
  String get settingsPlaintextExportSub => '按流水、账户、分类、往来账、订阅、存钱罐分别生成 UTF-8 CSV';

  @override
  String get plaintextExportWarningTitle => '确认导出明文数据';

  @override
  String get plaintextExportWarningBody => '明文文件不加密、谁拿到都能看。请仅在可信环境中保存或传输，确认后继续导出。';

  @override
  String get plaintextExportConfirmAction => '已知晓，继续导出';

  @override
  String plaintextExportSuccess(int count, String size) {
    return '已生成 $count 个 CSV 文件（$size）';
  }

  @override
  String get backupReminderBannerNeverTitle => '尚未导出加密备份';

  @override
  String backupReminderBannerOverdueTitle(int days) {
    return '已 $days 天未导出加密备份';
  }

  @override
  String get backupReminderBannerBody => '小钱兜数据仅存本地，建议定期导出加密备份以防换机丢失。';

  @override
  String get backupReminderActionNow => '立即备份';

  @override
  String get backupReminderBadgeDue => '建议备份';

  @override
  String get backupReminderDismissedToast => '已暂缓提醒，7 天内不再提示';

  @override
  String get settingsGlassEffectTitle => '液态玻璃效果';

  @override
  String get settingsGlassEffectSubOn => '开启顶部栏、底部导航与首页主卡的实时折射玻璃';

  @override
  String get settingsGlassEffectSubOff => '已回退为轻量磨砂样式，省电更流畅';

  @override
  String get settingsGlassEffectAutoDegraded => '检测到帧率低于 50fps，已自动切换为轻量磨砂并记住选择';

  @override
  String get settingsBookingFeedbackTitle => '记账成功轻量反馈';

  @override
  String get settingsBookingFeedbackSub => '记账成功后播放轻盈弹簧勾选反馈';

  @override
  String get balancesOwedToMe => '别人欠我';

  @override
  String get balancesOwedToMeSub => '应收';

  @override
  String get balancesIOwe => '我欠别人';

  @override
  String get balancesIOweSub => '应付';

  @override
  String get balancesNetPosition => '净往来（别人欠我 − 我欠别人）';

  @override
  String settlementDueUrgentChip(int count) {
    return '$count 笔到期提醒';
  }

  @override
  String get settlementDueDateLabel => '约定到期日（可选）';

  @override
  String get settlementDueDateClear => '清除到期日';

  @override
  String settlementDueOverdue(int days) {
    return '已逾期 $days 天';
  }

  @override
  String get settlementDueToday => '今天到期';

  @override
  String settlementDueInDays(int days) {
    return '$days 天后到期';
  }

  @override
  String get settlementSettleArchiveAction => '结清归档';

  @override
  String get settlementGenerateReminderAction => '催还文案';

  @override
  String get settlementReminderSheetTitle => '一键生成催还文案';

  @override
  String get settlementReminderSheetSub => '仅本地生成文本，复制到微信/短信发送，绝不联网';

  @override
  String get settlementReminderToneGentle => '温和礼貌';

  @override
  String get settlementReminderToneDirect => '简明直接';

  @override
  String get settlementReminderToneReimburse => '报销跟进';

  @override
  String get settlementReminderCopyAction => '复制文案';

  @override
  String get settlementReminderCopiedToast => '催还文案已复制到剪贴板';

  @override
  String get monthlyGoalsCardTitle => '本月目标';

  @override
  String get monthlyGoalsResetHint => '月底结算 · 次月自动清零刷新 · 未完成零惩罚';

  @override
  String get monthlyGoalsCustomizeAction => '自定义目标';

  @override
  String monthlyGoalsRemainingDays(int count) {
    return '还差 $count 天';
  }

  @override
  String monthlyGoalsRemainingTimes(int count) {
    return '还差 $count 次';
  }

  @override
  String get monthlyGoalsCompletedBadge => '已完成';

  @override
  String get monthlyGoalsCelebrationToast => '太棒了！本月目标已达成';

  @override
  String monthlyGoalLedgerDaysTitle(int target) {
    return '本月记账满 $target 天';
  }

  @override
  String monthlyGoalBudgetStreakTitle(int target) {
    return '连续 $target 天不超预算';
  }

  @override
  String monthlyGoalBackupTitle(int target) {
    return '本月完成 $target 次加密备份';
  }

  @override
  String monthlyGoalPiggyDepositsTitle(int target) {
    return '本月存钱罐存入 $target 次';
  }

  @override
  String get monthlyGoalsResetDefaults => '恢复默认目标';

  @override
  String get iosVoiceFallbackTitle => 'iOS 暂未内置离线语音引擎';

  @override
  String get iosVoiceFallbackBody =>
      '内置 sherpa-onnx 离线语音当前仅支持 Android。你可以直接点击金额输入框，使用 iOS 系统键盘自带听写快速输入。';

  @override
  String get iosPlatformNoticeTitle => 'iOS 自测版功能说明';

  @override
  String get iosPlatformNoticeBody =>
      '已支持本地 SQLCipher 加密、Face ID、本地提醒及 App 内文件导入/导出；内置离线语音与外部系统直享当前仅支持 Android，已自动降级为键盘听写与「文件」App 导入。';
}
