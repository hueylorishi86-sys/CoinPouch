// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'CoinPouch';

  @override
  String get appName => 'CoinPouch';

  @override
  String get navOverview => 'Overview';

  @override
  String get navClaims => 'Balances';

  @override
  String get navSubscriptions => 'Subscriptions';

  @override
  String get navSettings => 'Settings';

  @override
  String get badgeLocalOffline => 'Local Encrypted';

  @override
  String get actionSave => 'Save';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionUndo => 'Undo';

  @override
  String get actionClose => 'Close';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionConfirm => 'Confirm';

  @override
  String get actionDone => 'Done';

  @override
  String get actionBack => 'Back';

  @override
  String get actionMore => 'More options';

  @override
  String get actionSearch => 'Search';

  @override
  String get actionClearFilter => 'Clear filter';

  @override
  String get feedbackCopied => 'Copied to clipboard';

  @override
  String get commonAll => 'All';

  @override
  String get commonToday => 'Today';

  @override
  String get commonYesterday => 'Yesterday';

  @override
  String get commonLoading => 'Loading...';

  @override
  String get commonOptional => 'Optional';

  @override
  String get commonRequired => 'Required';

  @override
  String get commonModulePlaceholderTitle => 'Module ready for integration';

  @override
  String get commonModulePlaceholderSubtitle => 'Shell route wired and verified.';

  @override
  String commonItemCount(int count) {
    return '$count items';
  }

  @override
  String commonIncludesCurrencies(String breakdown) {
    return 'Includes $breakdown';
  }

  @override
  String get statusClaimDraft => 'Draft';

  @override
  String get statusClaimPending => 'Pending Submit';

  @override
  String get statusClaimSubmitted => 'In Review';

  @override
  String get statusClaimReimbursed => 'Reimbursed';

  @override
  String badgeDeadlineDays(int days) {
    return 'Due in ${days}d';
  }

  @override
  String get badgeOverdue => 'Overdue';

  @override
  String badgePayoutDelayed(int days) {
    return 'Unpaid ${days}d';
  }

  @override
  String get badgeOcrVerified => 'Verified';

  @override
  String get badgeOcrReview => 'Check OCR';

  @override
  String get badgeMissingReceipt => 'No Receipt';

  @override
  String get badgeDuplicate => 'Possible Duplicate';

  @override
  String get statusSubActive => 'Active';

  @override
  String get statusSubTrial => 'Free Trial';

  @override
  String badgeDueInDays(int days) {
    return 'In ${days}d';
  }

  @override
  String get badgeDueToday => 'Due Today';

  @override
  String get statusSubPendingCancel => 'To Cancel';

  @override
  String get statusSubCancelled => 'Cancelled';

  @override
  String get categoryTransport => 'Transport';

  @override
  String get categoryMeal => 'Meal';

  @override
  String get categoryLodging => 'Lodging';

  @override
  String get categoryOffice => 'Office';

  @override
  String get categoryTelecom => 'Telecom';

  @override
  String get categoryOther => 'Other';

  @override
  String get subCategoryAi => 'AI Tools';

  @override
  String get subCategoryStreaming => 'Streaming';

  @override
  String get subCategoryCloud => 'Cloud Storage';

  @override
  String get subCategoryProductivity => 'Productivity';

  @override
  String get subCategoryMusic => 'Music';

  @override
  String get subCategoryTelecom => 'Telecom & Internet';

  @override
  String get subCategoryFitness => 'Fitness';

  @override
  String get subCategoryReading => 'Reading';

  @override
  String get subCategoryOther => 'Other';

  @override
  String get billingCycleWeekly => 'Weekly';

  @override
  String get billingCycleMonthly => 'Monthly';

  @override
  String get billingCycleQuarterly => 'Quarterly';

  @override
  String get billingCycleYearly => 'Yearly';

  @override
  String billingCycleCustomDays(int days) {
    return 'Every $days days';
  }

  @override
  String get billingCycleCustomLabel => 'Custom Days';

  @override
  String get billingChannelAlipay => 'Alipay Auto-Debit';

  @override
  String get billingChannelWechatPay => 'WeChat Pay';

  @override
  String get billingChannelGooglePlay => 'Google Play';

  @override
  String get billingChannelAppleIap => 'App Store';

  @override
  String get billingChannelCreditCard => 'Credit Card';

  @override
  String get billingChannelBankDebit => 'Bank Debit';

  @override
  String get billingChannelPaypal => 'PayPal';

  @override
  String get billingChannelWebStripe => 'Web / Stripe';

  @override
  String get billingChannelOther => 'Other';

  @override
  String get dashboardKpiPendingClaims => 'Pending Reimbursements';

  @override
  String dashboardKpiPendingClaimsSub(int count) {
    return '$count active projects';
  }

  @override
  String get dashboardKpiUpcomingSubs => 'Next 30d Subscriptions';

  @override
  String dashboardKpiUpcomingSubsSub(int count) {
    return '$count upcoming charges';
  }

  @override
  String get dashboardUrgentHeader => 'Urgent Reminders';

  @override
  String get dashboardUrgentAllClear => 'All clear — no renewals or deadlines in the next 7 days';

  @override
  String get dashboardQuickActions => 'Quick Actions';

  @override
  String get dashboardQuickScan => 'Scan Receipt';

  @override
  String get dashboardQuickImportPdf => 'Import PDF';

  @override
  String get dashboardQuickAddSub => 'Add Sub';

  @override
  String get dashboardActionReviewSub => 'Review / Cancel Info';

  @override
  String get dashboardActionExportPack => 'Export Pack';

  @override
  String get dashboardActionFollowUp => 'Follow Up / Mark Paid';

  @override
  String get dashboardEmptyTitle => 'Stop losing money to forgotten claims & renewals';

  @override
  String get dashboardEmptyBody =>
      'Everything stays encrypted on your phone. Scan your first receipt or add a subscription to start.';

  @override
  String get dashboardEmptyPrimaryCta => 'Scan First Receipt';

  @override
  String get dashboardEmptySecondaryCta => 'Add First Subscription';

  @override
  String get dashboardLockTooltip => 'Lock app';

  @override
  String get dashboardSettingsTooltip => 'Open settings';

  @override
  String get permissionBannerTitle => 'Enable exact alerts to prevent missed renewals';

  @override
  String get permissionBannerBody =>
      'Allow notifications & exact alarms so renewal alerts fire on time.';

  @override
  String get permissionBannerAction => 'Open Settings';

  @override
  String get permissionOemTipsTitle =>
      'Background reliability tips (Xiaomi / Huawei / OPPO / vivo)';

  @override
  String get permissionOemTipsBody =>
      'Set battery usage to Unrestricted and allow Auto-start so scheduled renewal alerts are never delayed.';

  @override
  String get claimsTitle => 'Balances';

  @override
  String get claimsNewButton => 'New Project';

  @override
  String get claimsSearchHint => 'Search entries, people, or invoice no.';

  @override
  String get claimsSummaryOutOfPocket => 'Unreimbursed';

  @override
  String get claimsSummaryReimbursed => 'Reimbursed';

  @override
  String get claimDetailTitle => 'Claim Details';

  @override
  String get claimExportCta => 'Export Reimbursement Pack (PDF + Excel)';

  @override
  String get claimAddReceipt => 'Add Receipt';

  @override
  String get claimUploadMissing => 'Upload';

  @override
  String claimReceiptsHeader(int count) {
    return 'Receipts ($count)';
  }

  @override
  String claimMissingCount(int count) {
    return '$count missing';
  }

  @override
  String claimDeadlineLabel(String date) {
    return 'Deadline: $date';
  }

  @override
  String claimBudgetUsage(String spent, String budget, int percent) {
    return '$spent / $budget ($percent%)';
  }

  @override
  String get claimMarkPending => 'Mark as Pending';

  @override
  String get claimMarkSubmitted => 'Mark as Submitted';

  @override
  String get claimMarkReimbursed => 'Mark as Reimbursed';

  @override
  String get claimStatusUpdated => 'Project status updated';

  @override
  String get claimCreateDialogTitle => 'New Reimbursement Project';

  @override
  String get claimEditDialogTitle => 'Edit Project';

  @override
  String get claimProjectTitleLabel => 'Project Title *';

  @override
  String get claimBaseCurrencyLabel => 'Base Currency *';

  @override
  String get claimBudgetLabel => 'Budget Cap (Optional)';

  @override
  String get claimDeadlineFieldLabel => 'Submission Deadline';

  @override
  String get claimDeleteConfirmTitle => 'Delete reimbursement project?';

  @override
  String claimDeleteConfirmBody(int count) {
    return 'This will permanently remove this project and $count attached expenses.';
  }

  @override
  String get claimEmptyTitle => 'No reimbursement projects yet';

  @override
  String get claimEmptyBody =>
      'Create a project for a business trip or month to bundle receipts into print-ready PDF & Excel.';

  @override
  String get claimEmptyCreateCta => 'Create First Project';

  @override
  String get claimNoReceiptsTitle => 'Add your first receipt to this project';

  @override
  String get claimNoReceiptsScanCta => 'Scan / Import Receipt';

  @override
  String get claimNoReceiptsManualCta => 'Add Manual Entry';

  @override
  String get claimAttachmentPdf => 'PDF attached';

  @override
  String get claimAttachmentPhoto => 'Photo attached';

  @override
  String get claimAttachmentMissingFile => 'Original file missing — tap to re-attach';

  @override
  String get receiptConfirmTitle => 'Confirm Receipt';

  @override
  String get receiptEditTitle => 'Edit Receipt';

  @override
  String get receiptScanningBanner => 'Reading receipt offline on-device...';

  @override
  String receiptAutoFilledBanner(int count) {
    return 'Auto-filled $count fields · Review amber highlighted fields';
  }

  @override
  String get receiptOcrFailedBanner =>
      'Couldn\'t read text clearly — enter fields manually (original file saved)';

  @override
  String get receiptVerifyOcrHelper => 'Verify OCR result';

  @override
  String get receiptDuplicateTitle => 'Possible duplicate invoice detected';

  @override
  String receiptDuplicateBody(String merchant, String amount, String project, String date) {
    return 'Matches \'$merchant · $amount\' in $project on $date';
  }

  @override
  String get receiptDuplicateKeep => 'Keep Anyway';

  @override
  String get receiptDuplicateView => 'View Existing';

  @override
  String get receiptRetake => 'Retake';

  @override
  String get receiptCrop => 'Crop';

  @override
  String get receiptRawOcr => 'OCR Text';

  @override
  String get receiptRawOcrSheetTitle => 'Recognized OCR Text';

  @override
  String get receiptAttachBanner => 'Attach receipt photo or PDF (optional — can upload later)';

  @override
  String get receiptExchangeRateLabel => 'Exchange Rate';

  @override
  String receiptConvertedPreview(String amount, String currency) {
    return '≈ $amount $currency';
  }

  @override
  String get receiptCreateProjectOption => 'Create New Project';

  @override
  String get fieldAmountLabel => 'Amount *';

  @override
  String get fieldDateLabel => 'Date *';

  @override
  String get fieldMerchantLabel => 'Merchant';

  @override
  String get fieldCategoryLabel => 'Category *';

  @override
  String get fieldProjectLabel => 'Claim Project *';

  @override
  String get fieldInvoiceNoLabel => 'Invoice Number';

  @override
  String get fieldNotesLabel => 'Notes';

  @override
  String get receiptSaveCta => 'Save Receipt';

  @override
  String get receiptSavingCta => 'Saving...';

  @override
  String get receiptSavedFeedback => 'Receipt saved';

  @override
  String get discardChangesTitle => 'Discard unsaved changes?';

  @override
  String get discardChangesBody => 'Your edits will be lost if you leave this screen.';

  @override
  String get discardChangesConfirm => 'Discard';

  @override
  String get discardChangesKeep => 'Keep Editing';

  @override
  String get subsTitle => 'Subscription Radar';

  @override
  String get subsNewTitle => 'Add Subscription';

  @override
  String get subsEditTitle => 'Edit Subscription';

  @override
  String get subsDetailTitle => 'Subscription Details';

  @override
  String get subsViewMonthly => 'Monthly';

  @override
  String get subsViewAnnual => 'Annual';

  @override
  String get subsMonthlySpendLabel => 'Monthly Fixed Spend';

  @override
  String get subsAnnualSpendLabel => 'Annualized Spend';

  @override
  String subsActiveCount(int count) {
    return 'Active: $count';
  }

  @override
  String subsTrialCount(int count) {
    return 'Free Trials: $count';
  }

  @override
  String subsPotentialSavings(String amount) {
    return 'Can save $amount/mo';
  }

  @override
  String get subsFilterDueSoon => 'Due ≤7d';

  @override
  String get subsBucketDueToday => 'Due Today / Trial Ending';

  @override
  String get subsBucketNext7Days => 'Next 7 Days';

  @override
  String get subsBucketThisMonth => 'This Month';

  @override
  String get subsBucketLater => 'Later';

  @override
  String get subsBucketCancelled => 'Cancelled';

  @override
  String get subsCancelGuideLabel => 'Cancel path';

  @override
  String get subsCancelGuideHint => 'e.g., Settings → Billing → Cancel Plan';

  @override
  String get subsMarkRenewed => 'Renewed';

  @override
  String get subsMarkPendingCancel => 'To Cancel';

  @override
  String get subsMarkCancelled => 'Cancel Sub';

  @override
  String get subsFreeTrialToggle => 'Free Trial';

  @override
  String get subsNextBillingLabel => 'Next Billing Date *';

  @override
  String get subsTrialEndsLabel => 'Trial End Date *';

  @override
  String get subsBillingCycleLabel => 'Billing Cycle *';

  @override
  String get subsCustomDaysLabel => 'Cycle Length (Days) *';

  @override
  String get subsPaymentChannelLabel => 'Payment Channel';

  @override
  String get subsReminderOffsetsLabel => 'Remind Before Renewal';

  @override
  String subsReminderOffsetDays(int days) {
    return '${days}d';
  }

  @override
  String get subsReminderSameDay => 'Same day';

  @override
  String get subsTemplatesHeader => 'Quick Templates';

  @override
  String get subsTemplatesSearchHint => 'Search templates (e.g., ChatGPT, iCloud, Bilibili)';

  @override
  String get subsTemplateCustom => 'Custom';

  @override
  String get subsEmptyTitle => 'No subscriptions tracked yet';

  @override
  String get subsEmptyBody =>
      'Add memberships or free trials to get lock-screen reminders before auto-renewal.';

  @override
  String get subsEmptyPrimaryCta => 'Browse Templates & Add';

  @override
  String subsFilterEmpty(String filter) {
    return 'No subscriptions match \'$filter\'';
  }

  @override
  String get subsResyncReminders => 'Re-sync Reminders';

  @override
  String get quickCaptureTitle => 'Quick Add';

  @override
  String get quickCaptureCamera => 'Scan Receipt (Camera)';

  @override
  String get quickCaptureCameraSub => 'Auto-crop & offline OCR';

  @override
  String get quickCaptureGallery => 'Import Photo (Gallery)';

  @override
  String get quickCaptureGallerySub => 'WeChat / Didi / delivery screenshots';

  @override
  String get quickCapturePdf => 'Import E-Invoice (PDF)';

  @override
  String get quickCapturePdfSub => 'VAT e-invoices & flight itineraries';

  @override
  String get quickCaptureSub => 'Add Subscription';

  @override
  String get quickCaptureSubSub => 'Set renewal alerts & cancel memo';

  @override
  String get quickCaptureManual => 'Add manual expense without receipt';

  @override
  String get exportSheetTitle => 'Export Reimbursement Pack';

  @override
  String get exportOptionPdf => 'Merged A4 PDF (Cover Summary + Receipts)';

  @override
  String get exportOptionExcel => 'Standard Excel Ledger (.xlsx with SUM)';

  @override
  String get exportLayoutOneUp => '1 / A4 Page';

  @override
  String get exportLayoutTwoUp => '2 / A4 Page';

  @override
  String exportMissingWarning(int count) {
    return '$count items have no receipt file attached. They will appear in the Excel/cover table marked as \'Missing Receipt\'.';
  }

  @override
  String get exportSelectFormatError => 'Select at least one format (PDF or Excel)';

  @override
  String get exportGenerateCta => 'Generate Pack';

  @override
  String exportProgressStep(int current, int total) {
    return 'Processing receipt $current of $total...';
  }

  @override
  String get exportProgressExcel => 'Building Excel ledger...';

  @override
  String get exportReadyTitle => 'Reimbursement pack ready';

  @override
  String get exportShareCta => 'Share Pack';

  @override
  String get exportSaveDownloadsCta => 'Save to Downloads';

  @override
  String get exportMarkSubmittedPrompt =>
      'Sent to finance? Switch project to In Review to track payout.';

  @override
  String get exportMarkSubmittedCta => 'Mark as In Review';

  @override
  String get exportSkipBrokenCta => 'Export Skipping Broken File';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionGeneral => 'Preferences';

  @override
  String get settingsSectionSecurity => 'Privacy & Security';

  @override
  String get settingsSectionData => 'Local Backup & Data';

  @override
  String get settingsSectionNotifications => 'Reminder Health';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsThemeLabel => 'Appearance';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsLanguageLabel => 'Language';

  @override
  String get settingsLanguageSystem => 'System Default';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageZh => '简体中文';

  @override
  String get settingsDefaultCurrencyLabel => 'Default Base Currency';

  @override
  String get settingsExchangeRatesLabel => 'Offline Exchange Rates';

  @override
  String get settingsAppLockLabel => 'Biometric / Device Lock';

  @override
  String get settingsAppLockSub => 'Require fingerprint, face, or PIN to open CoinPouch';

  @override
  String get settingsPinLabel => '6-Digit App PIN';

  @override
  String get settingsPinStatusEnabled => 'PIN enabled';

  @override
  String get settingsPinStatusNotSet => 'Not set';

  @override
  String get settingsPinActionSet => 'Set PIN';

  @override
  String get settingsPinActionChange => 'Change PIN';

  @override
  String get settingsPinInputLabel => 'Enter 6-digit PIN';

  @override
  String get settingsPinConfirmLabel => 'Confirm 6-digit PIN';

  @override
  String get settingsPinMismatchError => 'Enter two matching 6-digit PINs';

  @override
  String get settingsUserGuideLabel => 'View User Guide';

  @override
  String get settingsUserGuideSub => 'Replay the 4-step walkthrough anytime';

  @override
  String get settingsBackupExportLabel => 'Export Encrypted Backup';

  @override
  String get settingsBackupExportSub => 'Save password-protected database & receipts archive';

  @override
  String get settingsBackupRestoreLabel => 'Restore Encrypted Backup';

  @override
  String get settingsBackupRestoreSub => 'Import a previously exported CoinPouch backup';

  @override
  String get settingsNotificationStatusLabel => 'Notification & Exact Alarm Status';

  @override
  String get settingsPrivacyStatement =>
      '100% offline-first. Your database and receipt files stay encrypted inside this device\'s private sandbox.';

  @override
  String get settingsVersionLabel => 'Version';

  @override
  String get errorSummaryTitle => 'Please fix the highlighted fields';

  @override
  String get errorAmountRequired => 'Enter an amount greater than 0';

  @override
  String get errorProjectRequired => 'Select or create a claim project';

  @override
  String get errorDateRequired => 'Choose a valid expense date';

  @override
  String get errorNameRequired => 'Enter a name';

  @override
  String get errorCustomDaysInvalid => 'Enter a cycle between 1 and 3650 days';

  @override
  String get errorDatabaseLoad => 'Could not open encrypted local database';

  @override
  String get errorStorageFull => 'Not enough local storage space to complete export';

  @override
  String get errorUnexpected => 'Something went wrong. Please try again.';

  @override
  String get errorNotificationSchedule => 'Some renewal reminders could not be scheduled';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingBack => 'Previous';

  @override
  String get onboardingGetStarted => 'Get Started';

  @override
  String get onboardingDoneReplay => 'Back to Settings';

  @override
  String onboardingStepProgress(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String onboardingA11yPageIndicator(int current, int total) {
    return 'Tutorial page $current of $total';
  }

  @override
  String get onboardingSlide1Badge => 'Local-First Privacy';

  @override
  String get onboardingSlide1Title => 'Protect Every Cent · 100% Local Encrypted';

  @override
  String get onboardingSlide1Body =>
      'Manage reimbursements and recurring subscriptions in one private ledger with zero reliance on the cloud.';

  @override
  String get onboardingSlide1Bullet1 =>
      'Encrypted SQLCipher sandbox protects your ledger and receipt originals on-device';

  @override
  String get onboardingSlide1Bullet2 => 'Zero ads, zero trackers, and zero financial upsells';

  @override
  String get onboardingSlide1Bullet3 =>
      'Zero cloud upload by default — export password-protected backups anytime';

  @override
  String get onboardingSlide2Badge => 'On-Device OCR';

  @override
  String get onboardingSlide2Title => '3-Second Capture · Offline EN/ZH OCR';

  @override
  String get onboardingSlide2Body =>
      'Capture paper receipts, screenshots, or PDF e-invoices in seconds—or share files straight from WeChat and Email.';

  @override
  String get onboardingSlide2Bullet1 =>
      'Camera scan, photo gallery, PDF import & direct Share Intent from WeChat/Email';

  @override
  String get onboardingSlide2Bullet2 =>
      'Offline Chinese & English OCR fills amount, date, merchant & invoice number';

  @override
  String get onboardingSlide2Bullet3 =>
      'Amber highlight flags low-confidence fields for 1-second verification';

  @override
  String get onboardingSlide3Badge => 'Finance-Ready Export';

  @override
  String get onboardingSlide3Title => 'One-Tap Reimbursement Pack (PDF + Excel)';

  @override
  String get onboardingSlide3Body =>
      'Group trips or monthly expenses into claim projects and generate print-ready packs built for finance review.';

  @override
  String get onboardingSlide3Bullet1 =>
      'Track Draft → Pending → In Review → Reimbursed status cleanly';

  @override
  String get onboardingSlide3Bullet2 => 'Overdue deadline and 15-day unpaid follow-up alerts';

  @override
  String get onboardingSlide3Bullet3 =>
      'Merged A4 PDF with cover summary + Excel (.xlsx) sheet with SUM formulas';

  @override
  String get onboardingSlide4Badge => 'Renewal Radar';

  @override
  String get onboardingSlide4Title => 'Subscription Renewal & Trial Radar';

  @override
  String get onboardingSlide4Body =>
      'Stop silent auto-renewals and surprise trial conversions with timely lock-screen alerts and saved cancel steps.';

  @override
  String get onboardingSlide4Bullet1 =>
      '18 built-in CN & global templates (ChatGPT, iCloud, Bilibili & more)';

  @override
  String get onboardingSlide4Bullet2 =>
      'Free-trial and multi-day renewal reminders ahead of every charge';

  @override
  String get onboardingSlide4Bullet3 =>
      'Save cancel-guide notes; allow notifications & exact alarms for on-time alerts';

  @override
  String a11yUrgentCount(int count) {
    return '$count urgent financial reminders';
  }

  @override
  String get a11yQuickAddFab => 'Quick add receipt or subscription';

  @override
  String get navLedger => 'Ledger';

  @override
  String get modeLedger => 'Daily Ledger';

  @override
  String get modeClaims => 'Balances';

  @override
  String get modeLedgerShort => 'Ledger';

  @override
  String get modeClaimsShort => 'Balances';

  @override
  String get modeDefaultSettingTitle => 'Default Work Mode';

  @override
  String get modeDefaultSettingSubtitle =>
      'Choose what opens first on Tab 2 (Overview always shows both)';

  @override
  String get modeLedgerFirstTitle => 'Bookkeeping First';

  @override
  String get modeLedgerFirstDesc =>
      'Best for everyday spending, budgets, and quick 3-second logging';

  @override
  String get modeClaimsFirstTitle => 'Balances First';

  @override
  String get modeClaimsFirstDesc =>
      'Best for frequent business travel, receipt OCR, and PDF/Excel export';

  @override
  String modeSwitchedHint(String mode) {
    return 'Switched to $mode';
  }

  @override
  String get a11yModeSwitcher => 'Switch between Daily Ledger and Balances';

  @override
  String get ledgerTitle => 'Daily Ledger';

  @override
  String get ledgerTypeExpense => 'Expense';

  @override
  String get ledgerTypeIncome => 'Income';

  @override
  String get ledgerViewTimeline => 'Timeline';

  @override
  String get ledgerViewCharts => 'Charts';

  @override
  String get ledgerPersonalSpend => 'Personal Net Spend';

  @override
  String get ledgerTotalIncome => 'Income';

  @override
  String get ledgerNetBalance => 'Net Balance';

  @override
  String get ledgerReimbursableExcluded => 'Reimb. Excl.';

  @override
  String ledgerReimbursableExcludedDetail(String amount) {
    return 'Excludes $amount company advance';
  }

  @override
  String ledgerDayExpenseSummary(String amount) {
    return 'Out $amount';
  }

  @override
  String ledgerDayIncomeSummary(String amount) {
    return 'In $amount';
  }

  @override
  String get ledgerFilterSubscription => 'Subscriptions';

  @override
  String get ledgerFilterReimbursable => 'Reimbursable';

  @override
  String get ledgerFilterAllAccounts => 'All Accounts';

  @override
  String get ledgerQuickAddTitle => 'Quick Entry';

  @override
  String get ledgerQuickAddSub => '3-second bookkeeping with built-in calculator';

  @override
  String get ledgerEditTitle => 'Edit Entry';

  @override
  String get ledgerNoteHint => 'Add a note...';

  @override
  String get ledgerQuickScenarios => 'Quick Tags';

  @override
  String get ledgerScenarioBreakfast => 'Breakfast';

  @override
  String get ledgerScenarioLunch => 'Lunch';

  @override
  String get ledgerScenarioCoffee => 'Coffee';

  @override
  String get ledgerScenarioTaxi => 'Taxi';

  @override
  String get ledgerScenarioSubway => 'Subway';

  @override
  String get ledgerScenarioDelivery => 'Delivery';

  @override
  String get ledgerScenarioGrocery => 'Grocery';

  @override
  String get ledgerToggleReimbursable => 'Company Advance · Sync Claim';

  @override
  String get ledgerToggleMakeSub => 'Set as Subscription';

  @override
  String get ledgerSaveAndNext => 'Save & Next';

  @override
  String ledgerSavedToast(String amount) {
    return 'Logged $amount';
  }

  @override
  String ledgerDeletedToast(String amount) {
    return 'Deleted entry ($amount)';
  }

  @override
  String get ledgerActionPromoteClaim => 'Convert to Reimbursement';

  @override
  String get ledgerActionViewClaim => 'View Linked Claim';

  @override
  String get ledgerActionMakeSub => 'Set as Recurring Subscription';

  @override
  String get ledgerActionViewSub => 'View Linked Subscription';

  @override
  String get ledgerBadgeReimbursablePending => 'Reimbursable';

  @override
  String get ledgerBadgeReimbursableLinked => 'Linked to Claim';

  @override
  String get ledgerBadgeFromLedger => 'From Ledger';

  @override
  String get ledgerEmptyTitle => 'No transactions this month';

  @override
  String get ledgerEmptyBody =>
      'Tap + to log an expense in 3 seconds with the built-in calculator.';

  @override
  String get ledgerEmptyCta => 'Log First Entry';

  @override
  String get ledgerCalcClear => 'Clear';

  @override
  String get ledgerCalcBackspace => 'Backspace';

  @override
  String get ledgerCalcEvaluate => 'Evaluate';

  @override
  String get ledgerCalcDone => 'Done';

  @override
  String get ledgerCalcErrorPositive => 'Total must be greater than 0';

  @override
  String get ledgerCalcErrorOverflow => 'Amount exceeds maximum limit';

  @override
  String get ledgerCatFood => 'Food';

  @override
  String get ledgerCatTransport => 'Transport';

  @override
  String get ledgerCatShopping => 'Shopping';

  @override
  String get ledgerCatHousing => 'Housing';

  @override
  String get ledgerCatUtilities => 'Utilities';

  @override
  String get ledgerCatEntertainment => 'Leisure';

  @override
  String get ledgerCatHealth => 'Health';

  @override
  String get ledgerCatTelecom => 'Telecom';

  @override
  String get ledgerCatClothing => 'Apparel';

  @override
  String get ledgerCatTravel => 'Travel';

  @override
  String get ledgerCatEducation => 'Education';

  @override
  String get ledgerCatSocial => 'Gifts';

  @override
  String get ledgerCatSubscription => 'Subscriptions';

  @override
  String get ledgerCatOtherExpense => 'Other';

  @override
  String get ledgerCatSalary => 'Salary';

  @override
  String get ledgerCatBonus => 'Bonus';

  @override
  String get ledgerCatReimbursement => 'Reimbursed';

  @override
  String get ledgerCatReimbursementIn => 'Reimbursed';

  @override
  String get ledgerCatInvestment => 'Investments';

  @override
  String get ledgerCatPartTime => 'Side Income';

  @override
  String get ledgerCatSideIncome => 'Side Income';

  @override
  String get ledgerCatOtherIncome => 'Other Income';

  @override
  String get ledgerAccountWechat => 'WeChat Pay';

  @override
  String get ledgerAccountAlipay => 'Alipay';

  @override
  String get ledgerAccountBankCard => 'Debit Card';

  @override
  String get ledgerAccountCreditCard => 'Credit Card';

  @override
  String get ledgerAccountCash => 'Cash';

  @override
  String get ledgerAccountOther => 'Other';

  @override
  String get budgetSettingTitle => 'Monthly Budget';

  @override
  String get budgetNotSet => 'Not set';

  @override
  String get budgetSheetTitle => 'Set Monthly Budget';

  @override
  String get budgetSheetSubtitle =>
      'Track personal spending pace with a live daily safe-spend meter.';

  @override
  String get budgetAmountLabel => 'Monthly Limit';

  @override
  String get budgetPresetsLabel => 'Quick Presets';

  @override
  String get budgetExcludeReimbursable => 'Exclude company reimbursable spend';

  @override
  String budgetRemainingSummary(String amount, String percent) {
    return 'Left $amount ($percent% used)';
  }

  @override
  String budgetOverSummary(String amount) {
    return 'Over budget by $amount';
  }

  @override
  String budgetDailySafeSpend(String amount) {
    return 'Safe: $amount/day';
  }

  @override
  String budgetDailySafePreview(int days, String amount) {
    return '$days days left this month · Safe $amount/day';
  }

  @override
  String get budgetSetupPrompt => 'Set a monthly budget to unlock Daily Safe Spend';

  @override
  String get budgetClearAction => 'Remove Budget';

  @override
  String budgetSavedToast(String amount) {
    return 'Monthly budget set to $amount';
  }

  @override
  String get chartAnalyticsTitle => 'Spending Analytics';

  @override
  String get chartExpenseBreakdown => 'Expense Breakdown';

  @override
  String get chartIncomeBreakdown => 'Income Breakdown';

  @override
  String get chartDailyTrendTitle => 'Daily Spending Trend';

  @override
  String get chartSevenDayTitle => '7-Day Trend · Top Categories';

  @override
  String get chartViewAll => 'View Charts';

  @override
  String chartDailyAverage(String amount) {
    return 'Avg $amount/d';
  }

  @override
  String chartDayTooltip(String date, String amount, int count) {
    return '$date · $amount ($count)';
  }

  @override
  String get chartFixedVsFlexibleTitle => 'Fixed Subscriptions vs Daily Spend';

  @override
  String chartFixedSubShare(String percent, String amount) {
    return 'Fixed Subs $percent% ($amount)';
  }

  @override
  String chartFlexibleSpendShare(String percent, String amount) {
    return 'Daily Spend $percent% ($amount)';
  }

  @override
  String chartCategoryCount(int count) {
    return '$count entries';
  }

  @override
  String get chartEmptyState => 'Add entries this month to see category & daily charts.';

  @override
  String a11yDonutSlice(String category, String amount, String percent) {
    return '$category, $amount, $percent percent';
  }

  @override
  String a11yDailyBar(String date, String amount) {
    return '$date: $amount spent';
  }

  @override
  String subLedgerDueBannerTitle(int count) {
    return '$count due subscriptions ready to log';
  }

  @override
  String subLedgerDueBannerSub(String summary, String total) {
    return '$summary · Total $total';
  }

  @override
  String get subLedgerSyncAllCta => 'Log All';

  @override
  String get subLedgerLogAndAdvance => 'Charged · Log to Ledger';

  @override
  String get subLedgerAdvanceOnly => 'Advance Cycle Only (No Entry)';

  @override
  String get subLedgerAlreadyLogged => 'Logged This Cycle';

  @override
  String get subLedgerLinkedBadge => 'Subscription';

  @override
  String subLedgerLoggedToast(String amount) {
    return 'Logged $amount & updated next renewal';
  }

  @override
  String get subLedgerViewInLedger => 'View Ledger';

  @override
  String get subLedgerHistoryTitle => 'Logged Ledger History';

  @override
  String subLedgerHistorySummary(int count, String total) {
    return '$count entries · $total';
  }

  @override
  String get subLedgerHistoryEmpty =>
      'No billing entries logged yet. Tap \"Charged · Log to Ledger\" to record and track.';

  @override
  String subLedgerSpendRatioPill(String percent) {
    return '$percent% of monthly spend';
  }

  @override
  String subLedgerCycleTag(String date) {
    return 'Cycle $date';
  }

  @override
  String get dashboardRecentActivity => 'Recent Activity';

  @override
  String get dashboardViewLedger => 'Open Ledger';

  @override
  String get dashboardRecentEmpty => 'Your latest ledger entries and claim updates appear here.';

  @override
  String get settingsGroupWorkspace => 'Workspace & Budget';

  @override
  String get settingsGroupAppearance => 'Appearance & Language';

  @override
  String get settingsGroupSecurity => 'Security & Local Backup';

  @override
  String get settingsGroupSystem => 'Reminders & Help';

  @override
  String get a11yQuickEntryLedger => 'Quick add bookkeeping entry';

  @override
  String get billImportTitle => 'Import Bills';

  @override
  String get billImportSubtitle => 'WeChat Pay, Alipay & Bank statements';

  @override
  String get billImportEntryAction => 'Import Bills';

  @override
  String get billImportQuickCaptureTitle => 'Import WeChat / Alipay / Bank Bills';

  @override
  String get billImportQuickCaptureSub => 'Auto-parse CSV, XLSX & PDF offline with dedup';

  @override
  String get billImportSettingsTitle => 'Bill Import & Batch History';

  @override
  String billImportSettingsSub(int count) {
    return '$count import batches saved locally';
  }

  @override
  String get billImportPickFileCta => 'Select Bill File (.csv / .xlsx / .pdf)';

  @override
  String get billImportPickAnotherCta => 'Choose Another File';

  @override
  String get billImportOfflineBadge => '100% offline parsing · Files never leave your device';

  @override
  String get billImportGuideTitle => 'How to export WeChat, Alipay & Bank bills';

  @override
  String get billImportGuideWechatTitle => 'WeChat Pay';

  @override
  String get billImportGuideWechatSteps =>
      'Me -> Services -> Wallet -> Bills -> FAQ -> Download Bill -> Personal Reconciliation -> Unzip emailed archive with password from WeChat Pay.';

  @override
  String get billImportGuideAlipayTitle => 'Alipay';

  @override
  String get billImportGuideAlipaySteps =>
      'Me -> Bills -> ... -> Issue Transaction Statement -> Personal Reconciliation -> Unzip emailed archive with password from Alipay messages.';

  @override
  String get billImportGuideBankTitle => 'Bank & Credit Card Statements';

  @override
  String get billImportGuideBankSteps =>
      'Export CSV, XLSX, or PDF statements from CMB, ICBC, CCB, ABC, BOC, BoCom, Bank of Chengdu, or any bank app. Multi-page PDFs and GBK/UTF-8 files are parsed 100% offline.';

  @override
  String get billImportGuideZipTip =>
      'Tip: Unzip emailed .zip archives with the password from WeChat/Alipay first, then pick the .csv or .xlsx file.';

  @override
  String get billImportSourceWechat => 'WeChat Pay';

  @override
  String get billImportSourceAlipay => 'Alipay';

  @override
  String get billImportSourceCmb => 'China Merchants Bank';

  @override
  String get billImportSourceIcbc => 'ICBC';

  @override
  String get billImportSourceCcb => 'CCB';

  @override
  String get billImportSourceAbc => 'ABC';

  @override
  String get billImportSourceBoc => 'Bank of China';

  @override
  String get billImportSourceBocom => 'Bank of Communications';

  @override
  String get billImportSourceBankGeneric => 'Bank Statement';

  @override
  String billImportTabReady(int count) {
    return 'Ready ($count)';
  }

  @override
  String billImportTabDuplicate(int count) {
    return 'Duplicates ($count)';
  }

  @override
  String billImportTabSkipped(int count) {
    return 'Skipped ($count)';
  }

  @override
  String get billImportSelectAll => 'Select All';

  @override
  String get billImportDeselectAll => 'Deselect All';

  @override
  String get billImportFilterNeedsReview => 'Needs Review';

  @override
  String get billImportEmptyTab => 'No entries in this tab';

  @override
  String billImportCommitCta(int count) {
    return 'Import $count Entries';
  }

  @override
  String billImportSelectedSummary(int count, String expense) {
    return '$count selected · Expense $expense';
  }

  @override
  String get billImportPreviewExpense => 'Expense to Import';

  @override
  String get billImportPreviewIncome => 'Income to Import';

  @override
  String billImportDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String billImportRowMeta(String date, String account) {
    return '$date · $account';
  }

  @override
  String get billImportEditCategoryTitle => 'Change Category';

  @override
  String get billImportParsing => 'Parsing bill offline...';

  @override
  String billImportParsingPdfProgress(int current, int total) {
    return 'Reading PDF page $current of $total...';
  }

  @override
  String billImportParsingPdfPage(int current) {
    return 'Reading PDF page $current...';
  }

  @override
  String get billImportImporting => 'Importing entries...';

  @override
  String get billImportSkipNeutral => 'Neutral transfer';

  @override
  String get billImportSkipInternal => 'Internal transfer / card repayment';

  @override
  String get billImportSkipRefundedClosed => 'Full refund or closed order';

  @override
  String get billImportSkipRefundRow => 'Refund entry';

  @override
  String get billImportSkipInvalid => 'Invalid date or zero amount';

  @override
  String get billImportDupExactId => 'Already imported (exact order ID)';

  @override
  String get billImportDupFingerprint => 'Already imported (exact match)';

  @override
  String get billImportDupInFile => 'Duplicate row inside file';

  @override
  String billImportDupCrossSource(String source) {
    return 'Likely duplicate of $source bill';
  }

  @override
  String get billImportDupManualMatch => 'Likely duplicate of manual entry';

  @override
  String get billImportWarnPartialRefund => 'Net after partial refund';

  @override
  String get billImportWarnFallbackCurrency => 'Default currency applied';

  @override
  String get billImportWarnCreditCardSign => 'Credit card sign rule applied';

  @override
  String get billImportSummaryTitle => 'Import Complete';

  @override
  String billImportSummaryStats(int imported, int skipped, int duplicates) {
    return 'Imported $imported · Skipped $skipped · Duplicates $duplicates';
  }

  @override
  String get billImportViewLedgerCta => 'View in Ledger';

  @override
  String get billImportUndoBatchCta => 'Undo This Import';

  @override
  String get billImportUndoConfirmTitle => 'Undo Import Batch?';

  @override
  String billImportUndoConfirmBody(int count, String filename) {
    return 'This will remove all $count transactions imported from \"$filename\". Linked claims and subscriptions will remain intact.';
  }

  @override
  String billImportUndoSuccessToast(int count) {
    return 'Removed $count imported transactions';
  }

  @override
  String billImportLatentSubTitle(int count) {
    return 'Found $count Possible Auto-Renewals';
  }

  @override
  String get billImportLatentSubSub => 'Recurring monthly charges detected in your bills';

  @override
  String billImportLatentSubMeta(int months, int day, String amount) {
    return '$months charges · Day $day · $amount';
  }

  @override
  String get billImportLatentSubAddCta => 'Add to Radar';

  @override
  String get billImportLatentSubAdded => 'Added';

  @override
  String get billImportHistoryTitle => 'Import Batch History';

  @override
  String get billImportHistoryTooltip => 'Batch History';

  @override
  String get billImportRecentBatches => 'Recent Import Batches';

  @override
  String get billImportHistoryEmpty =>
      'No bill imports yet. Import WeChat, Alipay, or bank CSV/XLSX/PDF statements in one tap.';

  @override
  String get billImportHistoryUndoAction => 'Undo Batch';

  @override
  String billImportHistoryBatchStats(int imported, int skipped, int duplicates) {
    return '$imported imported · $skipped skipped · $duplicates dup';
  }

  @override
  String get billImportManualMapTitle => 'Map Columns Manually';

  @override
  String get billImportManualMapSub =>
      'Unrecognized bank template. Select which columns contain the date and amount.';

  @override
  String get billImportManualMapHeaderRow => 'Header Row';

  @override
  String get billImportManualMapDateCol => 'Date Column';

  @override
  String get billImportManualMapAmountModeSingle => 'Single Amount Column';

  @override
  String get billImportManualMapAmountModeSplit => 'Split Debit / Credit';

  @override
  String get billImportManualMapAmountCol => 'Amount Column';

  @override
  String get billImportManualMapDebitCol => 'Expense / Debit Column';

  @override
  String get billImportManualMapCreditCol => 'Income / Credit Column';

  @override
  String get billImportManualMapMerchantCol => 'Merchant / Summary Column';

  @override
  String get billImportManualMapNotesCol => 'Notes Column (Optional)';

  @override
  String get billImportManualMapCurrencyCol => 'Currency Column (Optional)';

  @override
  String get billImportManualMapPreviewSample => 'Sample Rows Preview';

  @override
  String get billImportManualMapNone => 'None';

  @override
  String get billImportManualMapCreditCardSign => 'Positive numbers are expenses (Credit Card)';

  @override
  String get billImportManualMapApplyCta => 'Apply & Parse';

  @override
  String get billImportErrZipArchive =>
      'Please extract the .zip archive first (using the password from WeChat/Alipay), then select the .csv or .xlsx file.';

  @override
  String get billImportErrLegacyXls =>
      'Legacy .xls or password-protected spreadsheets are unsupported. Please re-save as unencrypted .xlsx or .csv.';

  @override
  String get billImportErrCorrupted =>
      'Could not read this file. Please verify it is a valid CSV, XLSX, or unencrypted PDF statement.';

  @override
  String get billImportErrEmpty => 'This file contains no readable transactions.';

  @override
  String get billImportErrTooLarge =>
      'File exceeds the 20 MB / 50,000-row local import limit. Please export a shorter date range.';

  @override
  String get billImportErrUnsupported =>
      'Unsupported file format. Please select a .csv, .xlsx, or .pdf statement.';

  @override
  String get billImportErrUnrecognizedHeaders =>
      'Could not detect columns automatically. Please map columns manually.';

  @override
  String get billImportErrBatchNotFound => 'Import batch not found or already undone.';

  @override
  String get radarCalendarTabLabel => 'Calendar';

  @override
  String get radarCalendarLegendNoSpend => 'No spend';

  @override
  String get radarCalendarLegendSafeDay => 'Safe day';

  @override
  String get radarCalendarLegendOverPace => 'Over pace';

  @override
  String get radarCalendarLegendSubDue => 'Sub due';

  @override
  String get radarCalendarLegendClaim => 'Claim';

  @override
  String get radarCalendarWeekdayMon => 'Mon';

  @override
  String get radarCalendarWeekdayTue => 'Tue';

  @override
  String get radarCalendarWeekdayWed => 'Wed';

  @override
  String get radarCalendarWeekdayThu => 'Thu';

  @override
  String get radarCalendarWeekdayFri => 'Fri';

  @override
  String get radarCalendarWeekdaySat => 'Sat';

  @override
  String get radarCalendarWeekdaySun => 'Sun';

  @override
  String radarCalendarSafeDaysPill(int count) {
    return '$count safe days';
  }

  @override
  String radarCalendarNoSpendDaysPill(int count) {
    return '$count no-spend';
  }

  @override
  String radarCalendarStreakPill(int days) {
    return '$days-day streak';
  }

  @override
  String radarCalendarDailyPaceHint(String amount) {
    return 'Daily cap $amount';
  }

  @override
  String get radarCalendarTodayBadge => 'Today';

  @override
  String radarCalendarDaySheetTitle(String date) {
    return '$date Summary';
  }

  @override
  String get radarCalendarDayExpenseLabel => 'Expense';

  @override
  String get radarCalendarDayIncomeLabel => 'Income';

  @override
  String get radarCalendarDayNetLabel => 'Personal Net';

  @override
  String get radarCalendarDayEmptyTitle => 'No entries on this day';

  @override
  String get radarCalendarDayEmptySub => 'Tap below to backfill a transaction for this date.';

  @override
  String get radarCalendarBackfillCta => 'Backfill This Day';

  @override
  String get radarCalendarMarkerSubLabel => 'Sub due';

  @override
  String get radarCalendarMarkerClaimLabel => 'Claim';

  @override
  String get radarCalendarSubEventsHeader => 'Subscriptions on This Day';

  @override
  String get radarCalendarClaimEventsHeader => 'Claim Milestones';

  @override
  String radarCalendarTransactionsHeader(int count) {
    return 'Ledger Entries ($count)';
  }

  @override
  String get radarCalendarClaimEventDeadline => 'Submission Deadline';

  @override
  String get radarCalendarClaimEventReimbursed => 'Reimbursed';

  @override
  String get radarCalendarSubEventLogged => 'Logged';

  @override
  String get radarCalendarSubEventScheduled => 'Scheduled';

  @override
  String get radarCalendarSubEventTrial => 'Trial Ends';

  @override
  String a11yRadarCalendarCell(String date, String expense, String income) {
    return '$date, spent $expense, income $income';
  }

  @override
  String get shieldTitle => 'Monthly Goals';

  @override
  String get shieldSubtitle => 'Total Value Rescued';

  @override
  String get shieldHeroCaption =>
      '100% derived offline from recovered claims, cancelled renewals & budget';

  @override
  String get shieldBreakdownClaims => 'Claims Recovered';

  @override
  String get shieldBreakdownSubs => 'Cancelled Subs Saved';

  @override
  String get shieldBreakdownBudget => 'Budget Remaining';

  @override
  String get shieldEntryCta => 'Shield & Receipt';

  @override
  String get shieldMonthlyReceiptCta => 'Monthly Receipt';

  @override
  String get shieldEmptyHint =>
      'Log expenses, cancel an unwanted renewal, or mark a claim reimbursed to grow your Shield.';

  @override
  String shieldBadgesSectionTitle(int unlocked, int total) {
    return 'Guard Badges ($unlocked/$total)';
  }

  @override
  String get shieldBadgeUnlocked => 'Unlocked';

  @override
  String get shieldBadgeLocked => 'Locked';

  @override
  String shieldBadgeProgress(int current, int target) {
    return '$current/$target';
  }

  @override
  String get shieldBadgeTrialSlayerTitle => 'Trial Slayer';

  @override
  String get shieldBadgeTrialSlayerDesc => 'Cancel at least 1 free trial before renewal';

  @override
  String get shieldBadgeGhostHunterTitle => 'Ghost Sub Hunter';

  @override
  String get shieldBadgeGhostHunterDesc => 'Cancel at least 1 recurring subscription';

  @override
  String get shieldBadgeOnTimeClaimerTitle => 'Zero-Leak Claimer';

  @override
  String get shieldBadgeOnTimeClaimerDesc => 'Complete at least 1 reimbursed claim project';

  @override
  String get shieldBadgeSevenDayGuardianTitle => '7-Day Guardian';

  @override
  String get shieldBadgeSevenDayGuardianDesc => 'Keep 7 consecutive budget-safe days';

  @override
  String get shieldBadgeBillDetectiveTitle => 'Bill Detective';

  @override
  String get shieldBadgeBillDetectiveDesc => 'Import at least 1 WeChat, Alipay, or bank statement';

  @override
  String get shieldBadgeLedgerStarterTitle => 'Ledger Pioneer';

  @override
  String get shieldBadgeLedgerStarterDesc => 'Record at least 10 ledger transactions';

  @override
  String get shieldGradeMaster => 'S · Vault Guardian';

  @override
  String get shieldGradeSteady => 'A · Steady Saver';

  @override
  String get shieldGradeAlert => 'B · Watchful';

  @override
  String get shieldGradeStarter => 'C · Getting Started';

  @override
  String get receiptCardTitle => 'Monthly Guard Receipt';

  @override
  String get receiptCardStoreHeader => 'COINPOUCH · LOCAL ENCRYPTED RECEIPT';

  @override
  String receiptCardPeriodLabel(String period) {
    return 'PERIOD $period';
  }

  @override
  String get receiptCardMaskToggle => 'Mask Amounts';

  @override
  String get receiptCardMaskedValue => '••••';

  @override
  String get receiptCardRowPersonalNet => 'Personal Net Spend';

  @override
  String get receiptCardRowTotalIncome => 'Total Income';

  @override
  String get receiptCardRowClaimsRecovered => 'Claims Recovered';

  @override
  String get receiptCardRowSubsSaved => 'Subs Intercepted';

  @override
  String get receiptCardRowSafeDays => 'Budget-Safe Days';

  @override
  String receiptCardSafeDaysValue(int safe, int total) {
    return '$safe/$total days';
  }

  @override
  String get receiptCardRowTopCategory => 'Top Spend Category';

  @override
  String get receiptCardTopCategoryNone => 'None yet';

  @override
  String get receiptCardRowGrade => 'Guard Rating';

  @override
  String get receiptCardTotalRescuedLabel => 'TOTAL RESCUED';

  @override
  String get receiptCardFooterMotto => '100% on-device encrypted · Guard every cent';

  @override
  String get receiptCardShareCta => 'Share Receipt Image';

  @override
  String get receiptCardSharingCta => 'Rendering receipt...';

  @override
  String receiptCardShareSubject(String period) {
    return 'CoinPouch Monthly Receipt ($period)';
  }

  @override
  String get receiptCardShareError => 'Could not export receipt image. Please try again.';

  @override
  String get receiptCardEmptyNote => 'Add entries this month to populate your receipt summary.';

  @override
  String claimReimbursedCelebration(String amount) {
    return 'Recovered $amount!';
  }

  @override
  String get claimReimbursedCelebrationSub => 'Added to your CoinPouch Shield';

  @override
  String get settingsShieldEntryTitle => 'Monthly Goals & Receipt';

  @override
  String get settingsShieldEntrySub =>
      'Track monthly habits, progress bars & monthly thermal receipt';

  @override
  String settingsVersionValue(String version, String build) {
    return 'v$version (Build $build)';
  }

  @override
  String get dashboardShieldBannerAction => 'View';

  @override
  String get ledgerSavedChip => 'Saved';

  @override
  String get piggyTitle => 'Piggy Bank';

  @override
  String get piggySubtitle => 'Watch every little saving grow';

  @override
  String get piggyTotalSaved => 'Total Saved in Jars';

  @override
  String piggyJarCount(int count) {
    return '$count jars';
  }

  @override
  String get piggyNewJar => 'New Jar';

  @override
  String get piggyEditJar => 'Edit Jar';

  @override
  String get piggyJarNameLabel => 'Jar Name';

  @override
  String get piggyJarNameHint => 'e.g. Travel Fund, Emergency';

  @override
  String get piggyJarTargetLabel => 'Goal Amount (Optional)';

  @override
  String get piggyDepositAction => 'Deposit';

  @override
  String get piggySpendAction => 'Spend';

  @override
  String get piggyWithdrawAction => 'Withdraw';

  @override
  String get piggyAlsoLogExpense => 'Also record as daily expense';

  @override
  String get piggyBalanceLabel => 'Balance';

  @override
  String get piggyGoalReached => 'Goal reached!';

  @override
  String piggyGoalProgress(int percent) {
    return '$percent% of goal';
  }

  @override
  String get piggyNoGoalSet => 'Flexible saving';

  @override
  String get piggyHistoryTitle => 'Jar Activity';

  @override
  String get piggyEmptyTitle => 'No savings jars yet';

  @override
  String get piggyEmptyDesc =>
      'Create a jar or import Alipay/bank statements to auto-detect savings';

  @override
  String get piggyDepositTitle => 'Deposit to Jar';

  @override
  String get piggySpendTitle => 'Spend from Jar';

  @override
  String get piggyWithdrawTitle => 'Withdraw from Jar';

  @override
  String get piggyAmountLabel => 'Amount';

  @override
  String get piggyNoteLabel => 'Note (Optional)';

  @override
  String get piggyCategoryLabel => 'Expense Category';

  @override
  String piggyDepositSuccess(String amount, String jar) {
    return 'Deposited $amount to $jar';
  }

  @override
  String piggySpendSuccess(String amount, String jar) {
    return 'Spent $amount from $jar';
  }

  @override
  String piggyWithdrawSuccess(String amount, String jar) {
    return 'Withdrew $amount from $jar';
  }

  @override
  String get piggyInsufficientBalance => 'Insufficient jar balance';

  @override
  String get piggyDeleteJar => 'Delete Jar';

  @override
  String piggyDeleteJarConfirm(String jar) {
    return 'Delete \"$jar\" and its jar history?';
  }

  @override
  String get piggyKindDeposit => 'Deposit';

  @override
  String get piggyKindSpend => 'Spend';

  @override
  String get piggyKindWithdraw => 'Withdraw';

  @override
  String get piggyDefaultJarName => 'Main Jar';

  @override
  String piggyBillDetectedBanner(int count, int deposits, int outflows) {
    return 'Auto-detected $count piggy-bank items ($deposits deposits · $outflows out)';
  }

  @override
  String get piggyBadgeTag => 'Piggy Bank';

  @override
  String get piggyQuickEntryTitle => 'Piggy Bank';

  @override
  String get piggyQuickEntrySub => 'Manage savings jars & goals';

  @override
  String get freeRecordTitle => 'Quick Note';

  @override
  String get freeRecordSubtitle => 'Type amount or \"Lunch 25\" to log';

  @override
  String get freeRecordInputHint => 'e.g. Coffee 18.5 or just 18.5';

  @override
  String get freeRecordSubmit => 'Log';

  @override
  String get freeRecordOpenCalculator => 'Keypad';

  @override
  String freeRecordQuickRecorded(String merchant, String amount) {
    return 'Logged: $merchant $amount';
  }

  @override
  String get freeRecordInvalidInput => 'Enter a valid amount, e.g. \"Lunch 25\"';

  @override
  String get freeRecordEntrySub => 'Log expenses or income in one tap';

  @override
  String get flowCalendarTab => 'Calendar';

  @override
  String get flowCalendarTitle => 'Cashflow Calendar';

  @override
  String get flowCalendarExpenseLegend => 'Expense light→deep';

  @override
  String get flowCalendarIncomeLegend => 'Income light→deep';

  @override
  String get flowCalendarDayNet => 'Day Net';

  @override
  String get flowCalendarJumpAction => 'Calendar';

  @override
  String get chartTapToExpandHint => 'Tap a category to expand items';

  @override
  String chartItemCount(int count) {
    return '$count items';
  }

  @override
  String get chartNoCategoryItems => 'No transactions in this category';

  @override
  String ledgerExpandMoreTransactions(int count) {
    return 'Show $count more transactions';
  }

  @override
  String get ledgerCollapseTransactions => 'Collapse transactions';

  @override
  String get ledgerCatTransfer => 'Transfer';

  @override
  String get ledgerCatDaily => 'Daily Goods';

  @override
  String get ledgerCatService => 'Services';

  @override
  String get ledgerCatConsumption => 'General';

  @override
  String get ledgerCatRedPacket => 'Red Packet';

  @override
  String get ledgerCatInvestExpense => 'Investment';

  @override
  String get ledgerCatRepayment => 'Repayment';

  @override
  String get ledgerCatBeauty => 'Beauty';

  @override
  String get ledgerCatParenting => 'Parenting';

  @override
  String get ledgerCatPets => 'Pets';

  @override
  String get freeRecordAccountLabel => 'Account';

  @override
  String get freeRecordVoiceAction => 'Voice';

  @override
  String get freeRecordVoiceListening => 'Listening…';

  @override
  String get freeRecordVoiceUnavailable => 'System voice input is unavailable on this device';

  @override
  String freeRecordAutoClassifyPreview(String category) {
    return 'Auto: $category';
  }

  @override
  String freeRecordNoteFallback(String note) {
    return 'Note: $note';
  }

  @override
  String get calcAddSubCategory => 'Add';

  @override
  String get calcAddSubCategoryTitle => 'Add Sub-category';

  @override
  String get calcAddSubCategoryHint => 'Sub-category name';

  @override
  String get calcNoteHint => 'Add a note';

  @override
  String get calcSaveAndNext => 'Save & Next';

  @override
  String get calcSave => 'Save';

  @override
  String get calcSelectSubCategory => 'Sub-category';

  @override
  String get navCenterAddCalculator => 'Quick Calculator';

  @override
  String get settlementFilterAll => 'All';

  @override
  String get settlementFilterReimburse => 'Reimburse';

  @override
  String get settlementFilterLend => 'Lent';

  @override
  String get settlementFilterBorrow => 'Owed';

  @override
  String get settlementFilterSettled => 'Settled / Archived';

  @override
  String get settlementNewAction => 'Add Balance';

  @override
  String get settlementNewTitle => 'New Balance Entry';

  @override
  String get settlementEditTitle => 'Edit Record';

  @override
  String get settlementKindReimburse => 'Reimburse';

  @override
  String get settlementKindLend => 'Lent Out';

  @override
  String get settlementKindBorrow => 'Borrowed';

  @override
  String get settlementTitleLabel => 'Purpose';

  @override
  String get settlementTitleHint => 'e.g. Business taxi, Lent to friend';

  @override
  String get settlementCounterpartyLabel => 'Person or Company (optional)';

  @override
  String get settlementCounterpartyHint => 'e.g. Alex, Finance';

  @override
  String get settlementAmountLabel => 'Amount';

  @override
  String get settlementDateLabel => 'Date';

  @override
  String get settlementNotesLabel => 'Notes (optional)';

  @override
  String get settlementMarkSettled => 'Settle & Archive';

  @override
  String get settlementMarkReopen => 'Reopen';

  @override
  String get settlementSettledToast => 'Settled and archived';

  @override
  String settlementSavedToast(String title, String amount) {
    return 'Saved: $title $amount';
  }

  @override
  String get settlementEmptyTitle => 'No balance records yet';

  @override
  String get settlementEmptyBody =>
      'Track advances, loans, and repayments separately from daily spending';

  @override
  String get settlementPendingReimburse => 'Pending Claims';

  @override
  String get settlementPendingLend => 'Receivable';

  @override
  String get settlementPendingBorrow => 'Payable';

  @override
  String get settlementInvoicePacksAction => 'Invoice Packs';

  @override
  String get settlementSectionTitle => 'Balances';

  @override
  String get settlementSectionEmpty => 'No pending claims or IOUs';

  @override
  String get settlementExcludedHint => 'Excluded from daily budget';

  @override
  String get quickCaptureSettlementTitle => 'Log Balance Entry';

  @override
  String get quickCaptureSettlementSub => 'Track claims, loans & debts outside daily budget';

  @override
  String get splashTagline => 'Catch every moment of life';

  @override
  String get voiceListeningSheetTitle => 'Listening…';

  @override
  String get voiceListeningSheetHint => 'Try: \"Coffee 18.5\" or \"Taxi 25\"';

  @override
  String get voiceListeningCancel => 'Cancel';

  @override
  String get voiceListeningDone => 'Done';

  @override
  String get voiceListeningRerecord => 'Re-record';

  @override
  String get voiceListeningLoadingModel => 'Preparing offline voice engine…';

  @override
  String get voiceListeningLiveCaption => 'Recognized';

  @override
  String get voiceListeningNoSpeechYet => 'Start speaking…';

  @override
  String get voiceGuideTitle => 'Voice Input Guide';

  @override
  String get voiceGuideSubtitle => 'Enable mic & system speech, or use keyboard dictation';

  @override
  String get voiceGuideSubtitleOffline =>
      'Built-in 100% offline speech recognition — allow mic permission to log by voice';

  @override
  String get voiceGuideStatusReady => 'Ready';

  @override
  String get voiceGuideStatusNeedPermission => 'Mic Needed';

  @override
  String get voiceGuideStatusKeyboardFallback => 'Keyboard Dictation';

  @override
  String get voiceGuideStep1Title => '1. Allow Microphone Permission';

  @override
  String get voiceGuideStep1Body =>
      'Tap \"Open System Settings\" below and allow Microphone access for CoinPouch.';

  @override
  String get voiceGuideStep2Title => '2. Enable System Speech Service';

  @override
  String get voiceGuideStep2Body =>
      'Enable system speech recognition under Phone Settings → Language & Input → Voice Input.';

  @override
  String get voiceGuideStep3Title => '3. Tip: Keyboard Voice Key';

  @override
  String get voiceGuideStep3Body =>
      'If your phone restricts direct speech services, tap the Quick Note box and press your keyboard\'s mic key for instant auto-categorization!';

  @override
  String get voiceGuideOpenSettingsAction => 'Open System Settings';

  @override
  String get voiceGuideUseKeyboardAction => 'Focus Input for Keyboard Mic';

  @override
  String get voicePermissionDeniedToast =>
      'Microphone permission denied. Follow the guide to enable.';

  @override
  String voiceAutoSavedToast(String merchant, String amount) {
    return 'Voice logged: $merchant $amount';
  }

  @override
  String get voiceFilledNeedsAmountToast => 'Voice text filled — add an amount to save';

  @override
  String get settingsGroupQuickVoice => 'Quick Entry & Voice';

  @override
  String get settingsGroupAssets => 'Savings & IOU';

  @override
  String get settingsDefaultAccountTitle => 'Default Payment Account';

  @override
  String get settingsDefaultAccountSub => 'Default account preselected in Quick Note & Calculator';

  @override
  String get settingsVoiceGuideTileTitle => 'Voice Input Setup Guide';

  @override
  String get settingsVoiceGuideTileSub => 'Check mic permission & OEM voice setup steps';

  @override
  String get settingsSettlementsTileTitle => 'Balances & IOU';

  @override
  String get settingsSettlementsTileSub => 'Track claims, loans & debts outside daily spending';

  @override
  String get settingsBackupDescV5 =>
      'Includes ledger, sub-categories, piggy bank, balances, subscriptions & receipts';

  @override
  String get settlementHeroNetReceivable => 'Net Receivable';

  @override
  String get settlementHeroReceivableTotal => 'Total Receivable';

  @override
  String get settlementQuickReimburse => 'Reimburse';

  @override
  String get settlementQuickLend => 'Lend';

  @override
  String get settlementQuickBorrow => 'Borrow';

  @override
  String get claimsQuickCaptureAction => 'Quick Add';

  @override
  String settlementCardCount(int count) {
    return '$count items';
  }

  @override
  String get settlementRecordRepayment => 'Record Repayment';

  @override
  String get settlementRecordCollection => 'Record Receipt';

  @override
  String get settlementPartialAction => 'Partial Pay';

  @override
  String get settlementPartiallySettledBadge => 'Partial';

  @override
  String settlementSettledProgressLabel(String settled, String total, String remaining) {
    return 'Paid $settled of $total · $remaining left';
  }

  @override
  String get settlementPaidAmountLabel => 'Settled Amount';

  @override
  String get settlementRemainingLabel => 'Remaining';

  @override
  String get settlementThisPaymentLabel => 'This Payment';

  @override
  String get settlementTabPartialRecord => 'Add Payment';

  @override
  String get settlementTabAdjustAmount => 'Adjust Amounts';

  @override
  String settlementPreviewRemaining(String amount) {
    return 'Remaining after: $amount';
  }

  @override
  String get settlementPreviewAutoSettle => 'Will auto-settle';

  @override
  String get settlementAdjustTotalLabel => 'Total Amount';

  @override
  String get settlementAdjustSettledLabel => 'Paid/Received Amount';

  @override
  String get settlementPaymentsHistoryTitle => 'Payment History';

  @override
  String get settlementPaymentsEmpty => 'No payments yet. Log partial amounts anytime.';

  @override
  String get settlementErrorExceedsRemaining => 'Amount exceeds remaining balance';

  @override
  String get settlementErrorSettledExceedsTotal => 'Settled amount cannot exceed total';

  @override
  String settlementPaymentSavedToast(String amount) {
    return 'Recorded $amount';
  }

  @override
  String get settlementPaymentDeletedToast => 'Payment removed';

  @override
  String get settlementAdjustedToast => 'Amounts updated';

  @override
  String get settlementQuickPayAll => 'Full Balance';

  @override
  String get settlementQuickPayHalf => '50%';

  @override
  String get settlementQuickPayQuarter => '25%';

  @override
  String get settlementSettleActionShort => 'Settle';

  @override
  String appLockLockedOutSeconds(int seconds) {
    return 'Too many attempts. Try again in ${seconds}s.';
  }

  @override
  String appLockLockedOutMinutes(int minutes) {
    return 'Too many attempts. Try again in $minutes min.';
  }

  @override
  String get permissionStatusGranted => 'Granted';

  @override
  String get permissionStatusDenied => 'Not Granted';

  @override
  String get permissionItemNotifications => 'Notifications';

  @override
  String get permissionItemExactAlarm => 'Exact Alarms';

  @override
  String get permissionItemMicrophone => 'Microphone (Voice)';

  @override
  String get permissionItemCamera => 'Camera (Receipts)';

  @override
  String get permissionActionAuthorize => 'Allow';

  @override
  String get permissionActionOpenSettings => 'Settings';

  @override
  String get permissionStatusCardTitle => 'System Permissions';

  @override
  String get permissionStatusCardSub =>
      'Refreshes immediately on grant and automatically on return from system settings';

  @override
  String get settingsPlaintextExportLabel => 'Export Plaintext Data (CSV)';

  @override
  String get settingsPlaintextExportSub =>
      'Generate 6 UTF-8 BOM CSV files (transactions, accounts, categories, balances, subscriptions, piggy bank)';

  @override
  String get plaintextExportWarningTitle => 'Confirm Plaintext Export';

  @override
  String get plaintextExportWarningBody =>
      'Plaintext files are not encrypted — anyone who obtains them can read your data. Keep them safe and confirm to continue.';

  @override
  String get plaintextExportConfirmAction => 'I Understand, Export';

  @override
  String plaintextExportSuccess(int count, String size) {
    return 'Exported $count CSV files ($size)';
  }

  @override
  String get backupReminderBannerNeverTitle => 'No encrypted backup yet';

  @override
  String backupReminderBannerOverdueTitle(int days) {
    return '$days days since last encrypted backup';
  }

  @override
  String get backupReminderBannerBody =>
      'CoinPouch stores data locally only. Export an encrypted backup periodically to prevent data loss.';

  @override
  String get backupReminderActionNow => 'Back Up Now';

  @override
  String get backupReminderBadgeDue => 'Backup due';

  @override
  String get backupReminderDismissedToast => 'Reminder snoozed for 7 days';

  @override
  String get settingsGlassEffectTitle => 'Liquid Glass Effect';

  @override
  String get settingsGlassEffectSubOn =>
      'Real-time refractive glass on top bar, nav dock & key home cards';

  @override
  String get settingsGlassEffectSubOff =>
      'Using lightweight frosted fallback for higher frame rates';

  @override
  String get settingsGlassEffectAutoDegraded =>
      'Auto-switched to frosted fallback after sustained <50fps (saved)';

  @override
  String get settingsBookingFeedbackTitle => 'Entry Saved Feedback';

  @override
  String get settingsBookingFeedbackSub =>
      'Show subtle spring checkmark feedback after saving an entry';

  @override
  String get balancesOwedToMe => 'Owed to Me';

  @override
  String get balancesOwedToMeSub => 'Receivable';

  @override
  String get balancesIOwe => 'I Owe';

  @override
  String get balancesIOweSub => 'Payable';

  @override
  String get balancesNetPosition => 'Net Balance (Owed to Me − I Owe)';

  @override
  String settlementDueUrgentChip(int count) {
    return '$count due soon';
  }

  @override
  String get settlementDueDateLabel => 'Due Date (Optional)';

  @override
  String get settlementDueDateClear => 'Clear due date';

  @override
  String settlementDueOverdue(int days) {
    return 'Overdue by ${days}d';
  }

  @override
  String get settlementDueToday => 'Due today';

  @override
  String settlementDueInDays(int days) {
    return 'Due in ${days}d';
  }

  @override
  String get settlementSettleArchiveAction => 'Settle & Archive';

  @override
  String get settlementGenerateReminderAction => 'Reminder Text';

  @override
  String get settlementReminderSheetTitle => 'Generate Reminder Text';

  @override
  String get settlementReminderSheetSub =>
      'Generated locally only — copy to send manually, never sent over network';

  @override
  String get settlementReminderToneGentle => 'Polite';

  @override
  String get settlementReminderToneDirect => 'Direct';

  @override
  String get settlementReminderToneReimburse => 'Claim Follow-up';

  @override
  String get settlementReminderCopyAction => 'Copy Text';

  @override
  String get settlementReminderCopiedToast => 'Reminder text copied';

  @override
  String get monthlyGoalsCardTitle => 'Monthly Goals';

  @override
  String get monthlyGoalsResetHint => 'Settles month-end · Resets next month · Zero penalty';

  @override
  String get monthlyGoalsCustomizeAction => 'Customize';

  @override
  String monthlyGoalsRemainingDays(int count) {
    return '${count}d left';
  }

  @override
  String monthlyGoalsRemainingTimes(int count) {
    return '$count left';
  }

  @override
  String get monthlyGoalsCompletedBadge => 'Completed';

  @override
  String get monthlyGoalsCelebrationToast => 'Awesome! Monthly goal achieved';

  @override
  String monthlyGoalLedgerDaysTitle(int target) {
    return 'Log expenses on $target days';
  }

  @override
  String monthlyGoalBudgetStreakTitle(int target) {
    return '$target-day under-budget streak';
  }

  @override
  String monthlyGoalBackupTitle(int target) {
    return 'Complete $target encrypted backup';
  }

  @override
  String monthlyGoalPiggyDepositsTitle(int target) {
    return 'Make $target piggy bank deposits';
  }

  @override
  String get monthlyGoalsResetDefaults => 'Reset Defaults';

  @override
  String get iosVoiceFallbackTitle => 'Offline Voice Engine Not Available on iOS';

  @override
  String get iosVoiceFallbackBody =>
      'The bundled sherpa-onnx offline speech engine is currently Android-only. Tap the input box to use iOS built-in keyboard dictation instead.';

  @override
  String get iosPlatformNoticeTitle => 'iOS Self-Test Capabilities';

  @override
  String get iosPlatformNoticeBody =>
      'Local SQLCipher encryption, Face ID, local reminders, and in-app file import/export are supported. Bundled offline voice and external Share Extension are Android-only and gracefully fall back to keyboard dictation and Files import.';
}
