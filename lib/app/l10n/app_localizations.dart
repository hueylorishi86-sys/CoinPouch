import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('zh')];

  /// Application display name
  ///
  /// In en, this message translates to:
  /// **'CoinPouch'**
  String get appTitle;

  /// Application brand name
  ///
  /// In en, this message translates to:
  /// **'CoinPouch'**
  String get appName;

  /// Bottom navigation tab 0: Dashboard overview
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navOverview;

  /// Bottom navigation tab 1: Reimbursement claims
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get navClaims;

  /// Bottom navigation tab 2: Recurring subscriptions radar
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get navSubscriptions;

  /// Bottom navigation tab 3: App settings
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Header pill indicating local-only encrypted storage
  ///
  /// In en, this message translates to:
  /// **'Local Encrypted'**
  String get badgeLocalOffline;

  /// No description provided for @actionSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// No description provided for @actionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// No description provided for @actionDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get actionDelete;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// No description provided for @actionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get actionCopy;

  /// No description provided for @actionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get actionConfirm;

  /// No description provided for @actionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// No description provided for @actionBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// No description provided for @actionMore.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get actionMore;

  /// No description provided for @actionSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get actionSearch;

  /// No description provided for @actionClearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get actionClearFilter;

  /// No description provided for @feedbackCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get feedbackCopied;

  /// No description provided for @commonAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAll;

  /// No description provided for @commonToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get commonToday;

  /// No description provided for @commonYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get commonYesterday;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get commonLoading;

  /// No description provided for @commonOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get commonOptional;

  /// No description provided for @commonRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get commonRequired;

  /// No description provided for @commonModulePlaceholderTitle.
  ///
  /// In en, this message translates to:
  /// **'Module ready for integration'**
  String get commonModulePlaceholderTitle;

  /// No description provided for @commonModulePlaceholderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shell route wired and verified.'**
  String get commonModulePlaceholderSubtitle;

  /// No description provided for @commonItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String commonItemCount(int count);

  /// No description provided for @commonIncludesCurrencies.
  ///
  /// In en, this message translates to:
  /// **'Includes {breakdown}'**
  String commonIncludesCurrencies(String breakdown);

  /// No description provided for @statusClaimDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusClaimDraft;

  /// No description provided for @statusClaimPending.
  ///
  /// In en, this message translates to:
  /// **'Pending Submit'**
  String get statusClaimPending;

  /// No description provided for @statusClaimSubmitted.
  ///
  /// In en, this message translates to:
  /// **'In Review'**
  String get statusClaimSubmitted;

  /// No description provided for @statusClaimReimbursed.
  ///
  /// In en, this message translates to:
  /// **'Reimbursed'**
  String get statusClaimReimbursed;

  /// No description provided for @badgeDeadlineDays.
  ///
  /// In en, this message translates to:
  /// **'Due in {days}d'**
  String badgeDeadlineDays(int days);

  /// No description provided for @badgeOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get badgeOverdue;

  /// No description provided for @badgePayoutDelayed.
  ///
  /// In en, this message translates to:
  /// **'Unpaid {days}d'**
  String badgePayoutDelayed(int days);

  /// No description provided for @badgeOcrVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get badgeOcrVerified;

  /// No description provided for @badgeOcrReview.
  ///
  /// In en, this message translates to:
  /// **'Check OCR'**
  String get badgeOcrReview;

  /// No description provided for @badgeMissingReceipt.
  ///
  /// In en, this message translates to:
  /// **'No Receipt'**
  String get badgeMissingReceipt;

  /// No description provided for @badgeDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Possible Duplicate'**
  String get badgeDuplicate;

  /// No description provided for @statusSubActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusSubActive;

  /// No description provided for @statusSubTrial.
  ///
  /// In en, this message translates to:
  /// **'Free Trial'**
  String get statusSubTrial;

  /// No description provided for @badgeDueInDays.
  ///
  /// In en, this message translates to:
  /// **'In {days}d'**
  String badgeDueInDays(int days);

  /// No description provided for @badgeDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due Today'**
  String get badgeDueToday;

  /// No description provided for @statusSubPendingCancel.
  ///
  /// In en, this message translates to:
  /// **'To Cancel'**
  String get statusSubPendingCancel;

  /// No description provided for @statusSubCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusSubCancelled;

  /// No description provided for @categoryTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get categoryTransport;

  /// No description provided for @categoryMeal.
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get categoryMeal;

  /// No description provided for @categoryLodging.
  ///
  /// In en, this message translates to:
  /// **'Lodging'**
  String get categoryLodging;

  /// No description provided for @categoryOffice.
  ///
  /// In en, this message translates to:
  /// **'Office'**
  String get categoryOffice;

  /// No description provided for @categoryTelecom.
  ///
  /// In en, this message translates to:
  /// **'Telecom'**
  String get categoryTelecom;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @subCategoryAi.
  ///
  /// In en, this message translates to:
  /// **'AI Tools'**
  String get subCategoryAi;

  /// No description provided for @subCategoryStreaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get subCategoryStreaming;

  /// No description provided for @subCategoryCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud Storage'**
  String get subCategoryCloud;

  /// No description provided for @subCategoryProductivity.
  ///
  /// In en, this message translates to:
  /// **'Productivity'**
  String get subCategoryProductivity;

  /// No description provided for @subCategoryMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get subCategoryMusic;

  /// No description provided for @subCategoryTelecom.
  ///
  /// In en, this message translates to:
  /// **'Telecom & Internet'**
  String get subCategoryTelecom;

  /// No description provided for @subCategoryFitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get subCategoryFitness;

  /// No description provided for @subCategoryReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get subCategoryReading;

  /// No description provided for @subCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get subCategoryOther;

  /// No description provided for @billingCycleWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get billingCycleWeekly;

  /// No description provided for @billingCycleMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get billingCycleMonthly;

  /// No description provided for @billingCycleQuarterly.
  ///
  /// In en, this message translates to:
  /// **'Quarterly'**
  String get billingCycleQuarterly;

  /// No description provided for @billingCycleYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get billingCycleYearly;

  /// No description provided for @billingCycleCustomDays.
  ///
  /// In en, this message translates to:
  /// **'Every {days} days'**
  String billingCycleCustomDays(int days);

  /// No description provided for @billingCycleCustomLabel.
  ///
  /// In en, this message translates to:
  /// **'Custom Days'**
  String get billingCycleCustomLabel;

  /// No description provided for @billingChannelAlipay.
  ///
  /// In en, this message translates to:
  /// **'Alipay Auto-Debit'**
  String get billingChannelAlipay;

  /// No description provided for @billingChannelWechatPay.
  ///
  /// In en, this message translates to:
  /// **'WeChat Pay'**
  String get billingChannelWechatPay;

  /// No description provided for @billingChannelGooglePlay.
  ///
  /// In en, this message translates to:
  /// **'Google Play'**
  String get billingChannelGooglePlay;

  /// No description provided for @billingChannelAppleIap.
  ///
  /// In en, this message translates to:
  /// **'App Store'**
  String get billingChannelAppleIap;

  /// No description provided for @billingChannelCreditCard.
  ///
  /// In en, this message translates to:
  /// **'Credit Card'**
  String get billingChannelCreditCard;

  /// No description provided for @billingChannelBankDebit.
  ///
  /// In en, this message translates to:
  /// **'Bank Debit'**
  String get billingChannelBankDebit;

  /// No description provided for @billingChannelPaypal.
  ///
  /// In en, this message translates to:
  /// **'PayPal'**
  String get billingChannelPaypal;

  /// No description provided for @billingChannelWebStripe.
  ///
  /// In en, this message translates to:
  /// **'Web / Stripe'**
  String get billingChannelWebStripe;

  /// No description provided for @billingChannelOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get billingChannelOther;

  /// No description provided for @dashboardKpiPendingClaims.
  ///
  /// In en, this message translates to:
  /// **'Pending Reimbursements'**
  String get dashboardKpiPendingClaims;

  /// No description provided for @dashboardKpiPendingClaimsSub.
  ///
  /// In en, this message translates to:
  /// **'{count} active projects'**
  String dashboardKpiPendingClaimsSub(int count);

  /// No description provided for @dashboardKpiUpcomingSubs.
  ///
  /// In en, this message translates to:
  /// **'Next 30d Subscriptions'**
  String get dashboardKpiUpcomingSubs;

  /// No description provided for @dashboardKpiUpcomingSubsSub.
  ///
  /// In en, this message translates to:
  /// **'{count} upcoming charges'**
  String dashboardKpiUpcomingSubsSub(int count);

  /// No description provided for @dashboardUrgentHeader.
  ///
  /// In en, this message translates to:
  /// **'Urgent Reminders'**
  String get dashboardUrgentHeader;

  /// No description provided for @dashboardUrgentAllClear.
  ///
  /// In en, this message translates to:
  /// **'All clear — no renewals or deadlines in the next 7 days'**
  String get dashboardUrgentAllClear;

  /// No description provided for @dashboardQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get dashboardQuickActions;

  /// No description provided for @dashboardQuickScan.
  ///
  /// In en, this message translates to:
  /// **'Scan Receipt'**
  String get dashboardQuickScan;

  /// No description provided for @dashboardQuickImportPdf.
  ///
  /// In en, this message translates to:
  /// **'Import PDF'**
  String get dashboardQuickImportPdf;

  /// No description provided for @dashboardQuickAddSub.
  ///
  /// In en, this message translates to:
  /// **'Add Sub'**
  String get dashboardQuickAddSub;

  /// No description provided for @dashboardActionReviewSub.
  ///
  /// In en, this message translates to:
  /// **'Review / Cancel Info'**
  String get dashboardActionReviewSub;

  /// No description provided for @dashboardActionExportPack.
  ///
  /// In en, this message translates to:
  /// **'Export Pack'**
  String get dashboardActionExportPack;

  /// No description provided for @dashboardActionFollowUp.
  ///
  /// In en, this message translates to:
  /// **'Follow Up / Mark Paid'**
  String get dashboardActionFollowUp;

  /// No description provided for @dashboardEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop losing money to forgotten claims & renewals'**
  String get dashboardEmptyTitle;

  /// No description provided for @dashboardEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Everything stays encrypted on your phone. Scan your first receipt or add a subscription to start.'**
  String get dashboardEmptyBody;

  /// No description provided for @dashboardEmptyPrimaryCta.
  ///
  /// In en, this message translates to:
  /// **'Scan First Receipt'**
  String get dashboardEmptyPrimaryCta;

  /// No description provided for @dashboardEmptySecondaryCta.
  ///
  /// In en, this message translates to:
  /// **'Add First Subscription'**
  String get dashboardEmptySecondaryCta;

  /// No description provided for @dashboardLockTooltip.
  ///
  /// In en, this message translates to:
  /// **'Lock app'**
  String get dashboardLockTooltip;

  /// No description provided for @dashboardSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get dashboardSettingsTooltip;

  /// No description provided for @permissionBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable exact alerts to prevent missed renewals'**
  String get permissionBannerTitle;

  /// No description provided for @permissionBannerBody.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications & exact alarms so renewal alerts fire on time.'**
  String get permissionBannerBody;

  /// No description provided for @permissionBannerAction.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get permissionBannerAction;

  /// No description provided for @permissionOemTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Background reliability tips (Xiaomi / Huawei / OPPO / vivo)'**
  String get permissionOemTipsTitle;

  /// No description provided for @permissionOemTipsBody.
  ///
  /// In en, this message translates to:
  /// **'Set battery usage to Unrestricted and allow Auto-start so scheduled renewal alerts are never delayed.'**
  String get permissionOemTipsBody;

  /// No description provided for @claimsTitle.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get claimsTitle;

  /// No description provided for @claimsNewButton.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get claimsNewButton;

  /// No description provided for @claimsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search entries, people, or invoice no.'**
  String get claimsSearchHint;

  /// No description provided for @claimsSummaryOutOfPocket.
  ///
  /// In en, this message translates to:
  /// **'Unreimbursed'**
  String get claimsSummaryOutOfPocket;

  /// No description provided for @claimsSummaryReimbursed.
  ///
  /// In en, this message translates to:
  /// **'Reimbursed'**
  String get claimsSummaryReimbursed;

  /// No description provided for @claimDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Claim Details'**
  String get claimDetailTitle;

  /// No description provided for @claimExportCta.
  ///
  /// In en, this message translates to:
  /// **'Export Reimbursement Pack (PDF + Excel)'**
  String get claimExportCta;

  /// No description provided for @claimAddReceipt.
  ///
  /// In en, this message translates to:
  /// **'Add Receipt'**
  String get claimAddReceipt;

  /// No description provided for @claimUploadMissing.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get claimUploadMissing;

  /// No description provided for @claimReceiptsHeader.
  ///
  /// In en, this message translates to:
  /// **'Receipts ({count})'**
  String claimReceiptsHeader(int count);

  /// No description provided for @claimMissingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} missing'**
  String claimMissingCount(int count);

  /// No description provided for @claimDeadlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Deadline: {date}'**
  String claimDeadlineLabel(String date);

  /// No description provided for @claimBudgetUsage.
  ///
  /// In en, this message translates to:
  /// **'{spent} / {budget} ({percent}%)'**
  String claimBudgetUsage(String spent, String budget, int percent);

  /// No description provided for @claimMarkPending.
  ///
  /// In en, this message translates to:
  /// **'Mark as Pending'**
  String get claimMarkPending;

  /// No description provided for @claimMarkSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Mark as Submitted'**
  String get claimMarkSubmitted;

  /// No description provided for @claimMarkReimbursed.
  ///
  /// In en, this message translates to:
  /// **'Mark as Reimbursed'**
  String get claimMarkReimbursed;

  /// No description provided for @claimStatusUpdated.
  ///
  /// In en, this message translates to:
  /// **'Project status updated'**
  String get claimStatusUpdated;

  /// No description provided for @claimCreateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'New Reimbursement Project'**
  String get claimCreateDialogTitle;

  /// No description provided for @claimEditDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Project'**
  String get claimEditDialogTitle;

  /// No description provided for @claimProjectTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Project Title *'**
  String get claimProjectTitleLabel;

  /// No description provided for @claimBaseCurrencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Base Currency *'**
  String get claimBaseCurrencyLabel;

  /// No description provided for @claimBudgetLabel.
  ///
  /// In en, this message translates to:
  /// **'Budget Cap (Optional)'**
  String get claimBudgetLabel;

  /// No description provided for @claimDeadlineFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Submission Deadline'**
  String get claimDeadlineFieldLabel;

  /// No description provided for @claimDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete reimbursement project?'**
  String get claimDeleteConfirmTitle;

  /// No description provided for @claimDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This will permanently remove this project and {count} attached expenses.'**
  String claimDeleteConfirmBody(int count);

  /// No description provided for @claimEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No reimbursement projects yet'**
  String get claimEmptyTitle;

  /// No description provided for @claimEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Create a project for a business trip or month to bundle receipts into print-ready PDF & Excel.'**
  String get claimEmptyBody;

  /// No description provided for @claimEmptyCreateCta.
  ///
  /// In en, this message translates to:
  /// **'Create First Project'**
  String get claimEmptyCreateCta;

  /// No description provided for @claimNoReceiptsTitle.
  ///
  /// In en, this message translates to:
  /// **'Add your first receipt to this project'**
  String get claimNoReceiptsTitle;

  /// No description provided for @claimNoReceiptsScanCta.
  ///
  /// In en, this message translates to:
  /// **'Scan / Import Receipt'**
  String get claimNoReceiptsScanCta;

  /// No description provided for @claimNoReceiptsManualCta.
  ///
  /// In en, this message translates to:
  /// **'Add Manual Entry'**
  String get claimNoReceiptsManualCta;

  /// No description provided for @claimAttachmentPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF attached'**
  String get claimAttachmentPdf;

  /// No description provided for @claimAttachmentPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo attached'**
  String get claimAttachmentPhoto;

  /// No description provided for @claimAttachmentMissingFile.
  ///
  /// In en, this message translates to:
  /// **'Original file missing — tap to re-attach'**
  String get claimAttachmentMissingFile;

  /// No description provided for @receiptConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Receipt'**
  String get receiptConfirmTitle;

  /// No description provided for @receiptEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Receipt'**
  String get receiptEditTitle;

  /// No description provided for @receiptScanningBanner.
  ///
  /// In en, this message translates to:
  /// **'Reading receipt offline on-device...'**
  String get receiptScanningBanner;

  /// No description provided for @receiptAutoFilledBanner.
  ///
  /// In en, this message translates to:
  /// **'Auto-filled {count} fields · Review amber highlighted fields'**
  String receiptAutoFilledBanner(int count);

  /// No description provided for @receiptOcrFailedBanner.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read text clearly — enter fields manually (original file saved)'**
  String get receiptOcrFailedBanner;

  /// No description provided for @receiptVerifyOcrHelper.
  ///
  /// In en, this message translates to:
  /// **'Verify OCR result'**
  String get receiptVerifyOcrHelper;

  /// No description provided for @receiptDuplicateTitle.
  ///
  /// In en, this message translates to:
  /// **'Possible duplicate invoice detected'**
  String get receiptDuplicateTitle;

  /// No description provided for @receiptDuplicateBody.
  ///
  /// In en, this message translates to:
  /// **'Matches \'{merchant} · {amount}\' in {project} on {date}'**
  String receiptDuplicateBody(String merchant, String amount, String project, String date);

  /// No description provided for @receiptDuplicateKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep Anyway'**
  String get receiptDuplicateKeep;

  /// No description provided for @receiptDuplicateView.
  ///
  /// In en, this message translates to:
  /// **'View Existing'**
  String get receiptDuplicateView;

  /// No description provided for @receiptRetake.
  ///
  /// In en, this message translates to:
  /// **'Retake'**
  String get receiptRetake;

  /// No description provided for @receiptCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get receiptCrop;

  /// No description provided for @receiptRawOcr.
  ///
  /// In en, this message translates to:
  /// **'OCR Text'**
  String get receiptRawOcr;

  /// No description provided for @receiptRawOcrSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Recognized OCR Text'**
  String get receiptRawOcrSheetTitle;

  /// No description provided for @receiptAttachBanner.
  ///
  /// In en, this message translates to:
  /// **'Attach receipt photo or PDF (optional — can upload later)'**
  String get receiptAttachBanner;

  /// No description provided for @receiptExchangeRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Exchange Rate'**
  String get receiptExchangeRateLabel;

  /// No description provided for @receiptConvertedPreview.
  ///
  /// In en, this message translates to:
  /// **'≈ {amount} {currency}'**
  String receiptConvertedPreview(String amount, String currency);

  /// No description provided for @receiptCreateProjectOption.
  ///
  /// In en, this message translates to:
  /// **'Create New Project'**
  String get receiptCreateProjectOption;

  /// No description provided for @fieldAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount *'**
  String get fieldAmountLabel;

  /// No description provided for @fieldDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date *'**
  String get fieldDateLabel;

  /// No description provided for @fieldMerchantLabel.
  ///
  /// In en, this message translates to:
  /// **'Merchant'**
  String get fieldMerchantLabel;

  /// No description provided for @fieldCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category *'**
  String get fieldCategoryLabel;

  /// No description provided for @fieldProjectLabel.
  ///
  /// In en, this message translates to:
  /// **'Claim Project *'**
  String get fieldProjectLabel;

  /// No description provided for @fieldInvoiceNoLabel.
  ///
  /// In en, this message translates to:
  /// **'Invoice Number'**
  String get fieldInvoiceNoLabel;

  /// No description provided for @fieldNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get fieldNotesLabel;

  /// No description provided for @receiptSaveCta.
  ///
  /// In en, this message translates to:
  /// **'Save Receipt'**
  String get receiptSaveCta;

  /// No description provided for @receiptSavingCta.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get receiptSavingCta;

  /// No description provided for @receiptSavedFeedback.
  ///
  /// In en, this message translates to:
  /// **'Receipt saved'**
  String get receiptSavedFeedback;

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesBody.
  ///
  /// In en, this message translates to:
  /// **'Your edits will be lost if you leave this screen.'**
  String get discardChangesBody;

  /// No description provided for @discardChangesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardChangesConfirm;

  /// No description provided for @discardChangesKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep Editing'**
  String get discardChangesKeep;

  /// No description provided for @subsTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription Radar'**
  String get subsTitle;

  /// No description provided for @subsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Subscription'**
  String get subsNewTitle;

  /// No description provided for @subsEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Subscription'**
  String get subsEditTitle;

  /// No description provided for @subsDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription Details'**
  String get subsDetailTitle;

  /// No description provided for @subsViewMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get subsViewMonthly;

  /// No description provided for @subsViewAnnual.
  ///
  /// In en, this message translates to:
  /// **'Annual'**
  String get subsViewAnnual;

  /// No description provided for @subsMonthlySpendLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly Fixed Spend'**
  String get subsMonthlySpendLabel;

  /// No description provided for @subsAnnualSpendLabel.
  ///
  /// In en, this message translates to:
  /// **'Annualized Spend'**
  String get subsAnnualSpendLabel;

  /// No description provided for @subsActiveCount.
  ///
  /// In en, this message translates to:
  /// **'Active: {count}'**
  String subsActiveCount(int count);

  /// No description provided for @subsTrialCount.
  ///
  /// In en, this message translates to:
  /// **'Free Trials: {count}'**
  String subsTrialCount(int count);

  /// No description provided for @subsPotentialSavings.
  ///
  /// In en, this message translates to:
  /// **'Can save {amount}/mo'**
  String subsPotentialSavings(String amount);

  /// No description provided for @subsFilterDueSoon.
  ///
  /// In en, this message translates to:
  /// **'Due ≤7d'**
  String get subsFilterDueSoon;

  /// No description provided for @subsBucketDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due Today / Trial Ending'**
  String get subsBucketDueToday;

  /// No description provided for @subsBucketNext7Days.
  ///
  /// In en, this message translates to:
  /// **'Next 7 Days'**
  String get subsBucketNext7Days;

  /// No description provided for @subsBucketThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get subsBucketThisMonth;

  /// No description provided for @subsBucketLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get subsBucketLater;

  /// No description provided for @subsBucketCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get subsBucketCancelled;

  /// No description provided for @subsCancelGuideLabel.
  ///
  /// In en, this message translates to:
  /// **'Cancel path'**
  String get subsCancelGuideLabel;

  /// No description provided for @subsCancelGuideHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Settings → Billing → Cancel Plan'**
  String get subsCancelGuideHint;

  /// No description provided for @subsMarkRenewed.
  ///
  /// In en, this message translates to:
  /// **'Renewed'**
  String get subsMarkRenewed;

  /// No description provided for @subsMarkPendingCancel.
  ///
  /// In en, this message translates to:
  /// **'To Cancel'**
  String get subsMarkPendingCancel;

  /// No description provided for @subsMarkCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancel Sub'**
  String get subsMarkCancelled;

  /// No description provided for @subsFreeTrialToggle.
  ///
  /// In en, this message translates to:
  /// **'Free Trial'**
  String get subsFreeTrialToggle;

  /// No description provided for @subsNextBillingLabel.
  ///
  /// In en, this message translates to:
  /// **'Next Billing Date *'**
  String get subsNextBillingLabel;

  /// No description provided for @subsTrialEndsLabel.
  ///
  /// In en, this message translates to:
  /// **'Trial End Date *'**
  String get subsTrialEndsLabel;

  /// No description provided for @subsBillingCycleLabel.
  ///
  /// In en, this message translates to:
  /// **'Billing Cycle *'**
  String get subsBillingCycleLabel;

  /// No description provided for @subsCustomDaysLabel.
  ///
  /// In en, this message translates to:
  /// **'Cycle Length (Days) *'**
  String get subsCustomDaysLabel;

  /// No description provided for @subsPaymentChannelLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment Channel'**
  String get subsPaymentChannelLabel;

  /// No description provided for @subsReminderOffsetsLabel.
  ///
  /// In en, this message translates to:
  /// **'Remind Before Renewal'**
  String get subsReminderOffsetsLabel;

  /// No description provided for @subsReminderOffsetDays.
  ///
  /// In en, this message translates to:
  /// **'{days}d'**
  String subsReminderOffsetDays(int days);

  /// No description provided for @subsReminderSameDay.
  ///
  /// In en, this message translates to:
  /// **'Same day'**
  String get subsReminderSameDay;

  /// No description provided for @subsTemplatesHeader.
  ///
  /// In en, this message translates to:
  /// **'Quick Templates'**
  String get subsTemplatesHeader;

  /// No description provided for @subsTemplatesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search templates (e.g., ChatGPT, iCloud, Bilibili)'**
  String get subsTemplatesSearchHint;

  /// No description provided for @subsTemplateCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get subsTemplateCustom;

  /// No description provided for @subsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No subscriptions tracked yet'**
  String get subsEmptyTitle;

  /// No description provided for @subsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add memberships or free trials to get lock-screen reminders before auto-renewal.'**
  String get subsEmptyBody;

  /// No description provided for @subsEmptyPrimaryCta.
  ///
  /// In en, this message translates to:
  /// **'Browse Templates & Add'**
  String get subsEmptyPrimaryCta;

  /// No description provided for @subsFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No subscriptions match \'{filter}\''**
  String subsFilterEmpty(String filter);

  /// No description provided for @subsResyncReminders.
  ///
  /// In en, this message translates to:
  /// **'Re-sync Reminders'**
  String get subsResyncReminders;

  /// No description provided for @quickCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Add'**
  String get quickCaptureTitle;

  /// No description provided for @quickCaptureCamera.
  ///
  /// In en, this message translates to:
  /// **'Scan Receipt (Camera)'**
  String get quickCaptureCamera;

  /// No description provided for @quickCaptureCameraSub.
  ///
  /// In en, this message translates to:
  /// **'Auto-crop & offline OCR'**
  String get quickCaptureCameraSub;

  /// No description provided for @quickCaptureGallery.
  ///
  /// In en, this message translates to:
  /// **'Import Photo (Gallery)'**
  String get quickCaptureGallery;

  /// No description provided for @quickCaptureGallerySub.
  ///
  /// In en, this message translates to:
  /// **'WeChat / Didi / delivery screenshots'**
  String get quickCaptureGallerySub;

  /// No description provided for @quickCapturePdf.
  ///
  /// In en, this message translates to:
  /// **'Import E-Invoice (PDF)'**
  String get quickCapturePdf;

  /// No description provided for @quickCapturePdfSub.
  ///
  /// In en, this message translates to:
  /// **'VAT e-invoices & flight itineraries'**
  String get quickCapturePdfSub;

  /// No description provided for @quickCaptureSub.
  ///
  /// In en, this message translates to:
  /// **'Add Subscription'**
  String get quickCaptureSub;

  /// No description provided for @quickCaptureSubSub.
  ///
  /// In en, this message translates to:
  /// **'Set renewal alerts & cancel memo'**
  String get quickCaptureSubSub;

  /// No description provided for @quickCaptureManual.
  ///
  /// In en, this message translates to:
  /// **'Add manual expense without receipt'**
  String get quickCaptureManual;

  /// No description provided for @exportSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Reimbursement Pack'**
  String get exportSheetTitle;

  /// No description provided for @exportOptionPdf.
  ///
  /// In en, this message translates to:
  /// **'Merged A4 PDF (Cover Summary + Receipts)'**
  String get exportOptionPdf;

  /// No description provided for @exportOptionExcel.
  ///
  /// In en, this message translates to:
  /// **'Standard Excel Ledger (.xlsx with SUM)'**
  String get exportOptionExcel;

  /// No description provided for @exportLayoutOneUp.
  ///
  /// In en, this message translates to:
  /// **'1 / A4 Page'**
  String get exportLayoutOneUp;

  /// No description provided for @exportLayoutTwoUp.
  ///
  /// In en, this message translates to:
  /// **'2 / A4 Page'**
  String get exportLayoutTwoUp;

  /// No description provided for @exportMissingWarning.
  ///
  /// In en, this message translates to:
  /// **'{count} items have no receipt file attached. They will appear in the Excel/cover table marked as \'Missing Receipt\'.'**
  String exportMissingWarning(int count);

  /// No description provided for @exportSelectFormatError.
  ///
  /// In en, this message translates to:
  /// **'Select at least one format (PDF or Excel)'**
  String get exportSelectFormatError;

  /// No description provided for @exportGenerateCta.
  ///
  /// In en, this message translates to:
  /// **'Generate Pack'**
  String get exportGenerateCta;

  /// No description provided for @exportProgressStep.
  ///
  /// In en, this message translates to:
  /// **'Processing receipt {current} of {total}...'**
  String exportProgressStep(int current, int total);

  /// No description provided for @exportProgressExcel.
  ///
  /// In en, this message translates to:
  /// **'Building Excel ledger...'**
  String get exportProgressExcel;

  /// No description provided for @exportReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Reimbursement pack ready'**
  String get exportReadyTitle;

  /// No description provided for @exportShareCta.
  ///
  /// In en, this message translates to:
  /// **'Share Pack'**
  String get exportShareCta;

  /// No description provided for @exportSaveDownloadsCta.
  ///
  /// In en, this message translates to:
  /// **'Save to Downloads'**
  String get exportSaveDownloadsCta;

  /// No description provided for @exportMarkSubmittedPrompt.
  ///
  /// In en, this message translates to:
  /// **'Sent to finance? Switch project to In Review to track payout.'**
  String get exportMarkSubmittedPrompt;

  /// No description provided for @exportMarkSubmittedCta.
  ///
  /// In en, this message translates to:
  /// **'Mark as In Review'**
  String get exportMarkSubmittedCta;

  /// No description provided for @exportSkipBrokenCta.
  ///
  /// In en, this message translates to:
  /// **'Export Skipping Broken File'**
  String get exportSkipBrokenCta;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSectionGeneral.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get settingsSectionGeneral;

  /// No description provided for @settingsSectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Security'**
  String get settingsSectionSecurity;

  /// No description provided for @settingsSectionData.
  ///
  /// In en, this message translates to:
  /// **'Local Backup & Data'**
  String get settingsSectionData;

  /// No description provided for @settingsSectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Reminder Health'**
  String get settingsSectionNotifications;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsThemeLabel.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsThemeLabel;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// No description provided for @settingsLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageLabel;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEn;

  /// No description provided for @settingsLanguageZh.
  ///
  /// In en, this message translates to:
  /// **'简体中文'**
  String get settingsLanguageZh;

  /// No description provided for @settingsDefaultCurrencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Default Base Currency'**
  String get settingsDefaultCurrencyLabel;

  /// No description provided for @settingsExchangeRatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Offline Exchange Rates'**
  String get settingsExchangeRatesLabel;

  /// No description provided for @settingsAppLockLabel.
  ///
  /// In en, this message translates to:
  /// **'Biometric / Device Lock'**
  String get settingsAppLockLabel;

  /// No description provided for @settingsAppLockSub.
  ///
  /// In en, this message translates to:
  /// **'Require fingerprint, face, or PIN to open CoinPouch'**
  String get settingsAppLockSub;

  /// No description provided for @settingsPinLabel.
  ///
  /// In en, this message translates to:
  /// **'6-Digit App PIN'**
  String get settingsPinLabel;

  /// No description provided for @settingsPinStatusEnabled.
  ///
  /// In en, this message translates to:
  /// **'PIN enabled'**
  String get settingsPinStatusEnabled;

  /// No description provided for @settingsPinStatusNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get settingsPinStatusNotSet;

  /// No description provided for @settingsPinActionSet.
  ///
  /// In en, this message translates to:
  /// **'Set PIN'**
  String get settingsPinActionSet;

  /// No description provided for @settingsPinActionChange.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get settingsPinActionChange;

  /// No description provided for @settingsPinInputLabel.
  ///
  /// In en, this message translates to:
  /// **'Enter 6-digit PIN'**
  String get settingsPinInputLabel;

  /// No description provided for @settingsPinConfirmLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm 6-digit PIN'**
  String get settingsPinConfirmLabel;

  /// No description provided for @settingsPinMismatchError.
  ///
  /// In en, this message translates to:
  /// **'Enter two matching 6-digit PINs'**
  String get settingsPinMismatchError;

  /// No description provided for @settingsUserGuideLabel.
  ///
  /// In en, this message translates to:
  /// **'View User Guide'**
  String get settingsUserGuideLabel;

  /// No description provided for @settingsUserGuideSub.
  ///
  /// In en, this message translates to:
  /// **'Replay the 4-step walkthrough anytime'**
  String get settingsUserGuideSub;

  /// No description provided for @settingsBackupExportLabel.
  ///
  /// In en, this message translates to:
  /// **'Export Encrypted Backup'**
  String get settingsBackupExportLabel;

  /// No description provided for @settingsBackupExportSub.
  ///
  /// In en, this message translates to:
  /// **'Save password-protected database & receipts archive'**
  String get settingsBackupExportSub;

  /// No description provided for @settingsBackupRestoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Restore Encrypted Backup'**
  String get settingsBackupRestoreLabel;

  /// No description provided for @settingsBackupRestoreSub.
  ///
  /// In en, this message translates to:
  /// **'Import a previously exported CoinPouch backup'**
  String get settingsBackupRestoreSub;

  /// No description provided for @settingsNotificationStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Notification & Exact Alarm Status'**
  String get settingsNotificationStatusLabel;

  /// No description provided for @settingsPrivacyStatement.
  ///
  /// In en, this message translates to:
  /// **'100% offline-first. Your database and receipt files stay encrypted inside this device\'s private sandbox.'**
  String get settingsPrivacyStatement;

  /// No description provided for @settingsVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get settingsVersionLabel;

  /// No description provided for @errorSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Please fix the highlighted fields'**
  String get errorSummaryTitle;

  /// No description provided for @errorAmountRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount greater than 0'**
  String get errorAmountRequired;

  /// No description provided for @errorProjectRequired.
  ///
  /// In en, this message translates to:
  /// **'Select or create a claim project'**
  String get errorProjectRequired;

  /// No description provided for @errorDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a valid expense date'**
  String get errorDateRequired;

  /// No description provided for @errorNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get errorNameRequired;

  /// No description provided for @errorCustomDaysInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a cycle between 1 and 3650 days'**
  String get errorCustomDaysInvalid;

  /// No description provided for @errorDatabaseLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not open encrypted local database'**
  String get errorDatabaseLoad;

  /// No description provided for @errorStorageFull.
  ///
  /// In en, this message translates to:
  /// **'Not enough local storage space to complete export'**
  String get errorStorageFull;

  /// No description provided for @errorUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorUnexpected;

  /// No description provided for @errorNotificationSchedule.
  ///
  /// In en, this message translates to:
  /// **'Some renewal reminders could not be scheduled'**
  String get errorNotificationSchedule;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingBack.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get onboardingBack;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardingGetStarted;

  /// No description provided for @onboardingDoneReplay.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get onboardingDoneReplay;

  /// No description provided for @onboardingStepProgress.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String onboardingStepProgress(int current, int total);

  /// No description provided for @onboardingA11yPageIndicator.
  ///
  /// In en, this message translates to:
  /// **'Tutorial page {current} of {total}'**
  String onboardingA11yPageIndicator(int current, int total);

  /// No description provided for @onboardingSlide1Badge.
  ///
  /// In en, this message translates to:
  /// **'Local-First Privacy'**
  String get onboardingSlide1Badge;

  /// No description provided for @onboardingSlide1Title.
  ///
  /// In en, this message translates to:
  /// **'Protect Every Cent · 100% Local Encrypted'**
  String get onboardingSlide1Title;

  /// No description provided for @onboardingSlide1Body.
  ///
  /// In en, this message translates to:
  /// **'Manage reimbursements and recurring subscriptions in one private ledger with zero reliance on the cloud.'**
  String get onboardingSlide1Body;

  /// No description provided for @onboardingSlide1Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Encrypted SQLCipher sandbox protects your ledger and receipt originals on-device'**
  String get onboardingSlide1Bullet1;

  /// No description provided for @onboardingSlide1Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Zero ads, zero trackers, and zero financial upsells'**
  String get onboardingSlide1Bullet2;

  /// No description provided for @onboardingSlide1Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Zero cloud upload by default — export password-protected backups anytime'**
  String get onboardingSlide1Bullet3;

  /// No description provided for @onboardingSlide2Badge.
  ///
  /// In en, this message translates to:
  /// **'On-Device OCR'**
  String get onboardingSlide2Badge;

  /// No description provided for @onboardingSlide2Title.
  ///
  /// In en, this message translates to:
  /// **'3-Second Capture · Offline EN/ZH OCR'**
  String get onboardingSlide2Title;

  /// No description provided for @onboardingSlide2Body.
  ///
  /// In en, this message translates to:
  /// **'Capture paper receipts, screenshots, or PDF e-invoices in seconds—or share files straight from WeChat and Email.'**
  String get onboardingSlide2Body;

  /// No description provided for @onboardingSlide2Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Camera scan, photo gallery, PDF import & direct Share Intent from WeChat/Email'**
  String get onboardingSlide2Bullet1;

  /// No description provided for @onboardingSlide2Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Offline Chinese & English OCR fills amount, date, merchant & invoice number'**
  String get onboardingSlide2Bullet2;

  /// No description provided for @onboardingSlide2Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Amber highlight flags low-confidence fields for 1-second verification'**
  String get onboardingSlide2Bullet3;

  /// No description provided for @onboardingSlide3Badge.
  ///
  /// In en, this message translates to:
  /// **'Finance-Ready Export'**
  String get onboardingSlide3Badge;

  /// No description provided for @onboardingSlide3Title.
  ///
  /// In en, this message translates to:
  /// **'One-Tap Reimbursement Pack (PDF + Excel)'**
  String get onboardingSlide3Title;

  /// No description provided for @onboardingSlide3Body.
  ///
  /// In en, this message translates to:
  /// **'Group trips or monthly expenses into claim projects and generate print-ready packs built for finance review.'**
  String get onboardingSlide3Body;

  /// No description provided for @onboardingSlide3Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Track Draft → Pending → In Review → Reimbursed status cleanly'**
  String get onboardingSlide3Bullet1;

  /// No description provided for @onboardingSlide3Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Overdue deadline and 15-day unpaid follow-up alerts'**
  String get onboardingSlide3Bullet2;

  /// No description provided for @onboardingSlide3Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Merged A4 PDF with cover summary + Excel (.xlsx) sheet with SUM formulas'**
  String get onboardingSlide3Bullet3;

  /// No description provided for @onboardingSlide4Badge.
  ///
  /// In en, this message translates to:
  /// **'Renewal Radar'**
  String get onboardingSlide4Badge;

  /// No description provided for @onboardingSlide4Title.
  ///
  /// In en, this message translates to:
  /// **'Subscription Renewal & Trial Radar'**
  String get onboardingSlide4Title;

  /// No description provided for @onboardingSlide4Body.
  ///
  /// In en, this message translates to:
  /// **'Stop silent auto-renewals and surprise trial conversions with timely lock-screen alerts and saved cancel steps.'**
  String get onboardingSlide4Body;

  /// No description provided for @onboardingSlide4Bullet1.
  ///
  /// In en, this message translates to:
  /// **'18 built-in CN & global templates (ChatGPT, iCloud, Bilibili & more)'**
  String get onboardingSlide4Bullet1;

  /// No description provided for @onboardingSlide4Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Free-trial and multi-day renewal reminders ahead of every charge'**
  String get onboardingSlide4Bullet2;

  /// No description provided for @onboardingSlide4Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Save cancel-guide notes; allow notifications & exact alarms for on-time alerts'**
  String get onboardingSlide4Bullet3;

  /// No description provided for @a11yUrgentCount.
  ///
  /// In en, this message translates to:
  /// **'{count} urgent financial reminders'**
  String a11yUrgentCount(int count);

  /// No description provided for @a11yQuickAddFab.
  ///
  /// In en, this message translates to:
  /// **'Quick add receipt or subscription'**
  String get a11yQuickAddFab;

  /// No description provided for @navLedger.
  ///
  /// In en, this message translates to:
  /// **'Ledger'**
  String get navLedger;

  /// No description provided for @modeLedger.
  ///
  /// In en, this message translates to:
  /// **'Daily Ledger'**
  String get modeLedger;

  /// No description provided for @modeClaims.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get modeClaims;

  /// No description provided for @modeLedgerShort.
  ///
  /// In en, this message translates to:
  /// **'Ledger'**
  String get modeLedgerShort;

  /// No description provided for @modeClaimsShort.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get modeClaimsShort;

  /// No description provided for @modeDefaultSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Default Work Mode'**
  String get modeDefaultSettingTitle;

  /// No description provided for @modeDefaultSettingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what opens first on Tab 2 (Overview always shows both)'**
  String get modeDefaultSettingSubtitle;

  /// No description provided for @modeLedgerFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookkeeping First'**
  String get modeLedgerFirstTitle;

  /// No description provided for @modeLedgerFirstDesc.
  ///
  /// In en, this message translates to:
  /// **'Best for everyday spending, budgets, and quick 3-second logging'**
  String get modeLedgerFirstDesc;

  /// No description provided for @modeClaimsFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Balances First'**
  String get modeClaimsFirstTitle;

  /// No description provided for @modeClaimsFirstDesc.
  ///
  /// In en, this message translates to:
  /// **'Best for frequent business travel, receipt OCR, and PDF/Excel export'**
  String get modeClaimsFirstDesc;

  /// No description provided for @modeSwitchedHint.
  ///
  /// In en, this message translates to:
  /// **'Switched to {mode}'**
  String modeSwitchedHint(String mode);

  /// No description provided for @a11yModeSwitcher.
  ///
  /// In en, this message translates to:
  /// **'Switch between Daily Ledger and Balances'**
  String get a11yModeSwitcher;

  /// No description provided for @ledgerTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Ledger'**
  String get ledgerTitle;

  /// No description provided for @ledgerTypeExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get ledgerTypeExpense;

  /// No description provided for @ledgerTypeIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get ledgerTypeIncome;

  /// No description provided for @ledgerViewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get ledgerViewTimeline;

  /// No description provided for @ledgerViewCharts.
  ///
  /// In en, this message translates to:
  /// **'Charts'**
  String get ledgerViewCharts;

  /// No description provided for @ledgerPersonalSpend.
  ///
  /// In en, this message translates to:
  /// **'Personal Net Spend'**
  String get ledgerPersonalSpend;

  /// No description provided for @ledgerTotalIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get ledgerTotalIncome;

  /// No description provided for @ledgerNetBalance.
  ///
  /// In en, this message translates to:
  /// **'Net Balance'**
  String get ledgerNetBalance;

  /// No description provided for @ledgerReimbursableExcluded.
  ///
  /// In en, this message translates to:
  /// **'Reimb. Excl.'**
  String get ledgerReimbursableExcluded;

  /// No description provided for @ledgerReimbursableExcludedDetail.
  ///
  /// In en, this message translates to:
  /// **'Excludes {amount} company advance'**
  String ledgerReimbursableExcludedDetail(String amount);

  /// No description provided for @ledgerDayExpenseSummary.
  ///
  /// In en, this message translates to:
  /// **'Out {amount}'**
  String ledgerDayExpenseSummary(String amount);

  /// No description provided for @ledgerDayIncomeSummary.
  ///
  /// In en, this message translates to:
  /// **'In {amount}'**
  String ledgerDayIncomeSummary(String amount);

  /// No description provided for @ledgerFilterSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get ledgerFilterSubscription;

  /// No description provided for @ledgerFilterReimbursable.
  ///
  /// In en, this message translates to:
  /// **'Reimbursable'**
  String get ledgerFilterReimbursable;

  /// No description provided for @ledgerFilterAllAccounts.
  ///
  /// In en, this message translates to:
  /// **'All Accounts'**
  String get ledgerFilterAllAccounts;

  /// No description provided for @ledgerQuickAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Entry'**
  String get ledgerQuickAddTitle;

  /// No description provided for @ledgerQuickAddSub.
  ///
  /// In en, this message translates to:
  /// **'3-second bookkeeping with built-in calculator'**
  String get ledgerQuickAddSub;

  /// No description provided for @ledgerEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Entry'**
  String get ledgerEditTitle;

  /// No description provided for @ledgerNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Add a note...'**
  String get ledgerNoteHint;

  /// No description provided for @ledgerQuickScenarios.
  ///
  /// In en, this message translates to:
  /// **'Quick Tags'**
  String get ledgerQuickScenarios;

  /// No description provided for @ledgerScenarioBreakfast.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get ledgerScenarioBreakfast;

  /// No description provided for @ledgerScenarioLunch.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get ledgerScenarioLunch;

  /// No description provided for @ledgerScenarioCoffee.
  ///
  /// In en, this message translates to:
  /// **'Coffee'**
  String get ledgerScenarioCoffee;

  /// No description provided for @ledgerScenarioTaxi.
  ///
  /// In en, this message translates to:
  /// **'Taxi'**
  String get ledgerScenarioTaxi;

  /// No description provided for @ledgerScenarioSubway.
  ///
  /// In en, this message translates to:
  /// **'Subway'**
  String get ledgerScenarioSubway;

  /// No description provided for @ledgerScenarioDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get ledgerScenarioDelivery;

  /// No description provided for @ledgerScenarioGrocery.
  ///
  /// In en, this message translates to:
  /// **'Grocery'**
  String get ledgerScenarioGrocery;

  /// No description provided for @ledgerToggleReimbursable.
  ///
  /// In en, this message translates to:
  /// **'Company Advance · Sync Claim'**
  String get ledgerToggleReimbursable;

  /// No description provided for @ledgerToggleMakeSub.
  ///
  /// In en, this message translates to:
  /// **'Set as Subscription'**
  String get ledgerToggleMakeSub;

  /// No description provided for @ledgerSaveAndNext.
  ///
  /// In en, this message translates to:
  /// **'Save & Next'**
  String get ledgerSaveAndNext;

  /// No description provided for @ledgerSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Logged {amount}'**
  String ledgerSavedToast(String amount);

  /// No description provided for @ledgerDeletedToast.
  ///
  /// In en, this message translates to:
  /// **'Deleted entry ({amount})'**
  String ledgerDeletedToast(String amount);

  /// No description provided for @ledgerActionPromoteClaim.
  ///
  /// In en, this message translates to:
  /// **'Convert to Reimbursement'**
  String get ledgerActionPromoteClaim;

  /// No description provided for @ledgerActionViewClaim.
  ///
  /// In en, this message translates to:
  /// **'View Linked Claim'**
  String get ledgerActionViewClaim;

  /// No description provided for @ledgerActionMakeSub.
  ///
  /// In en, this message translates to:
  /// **'Set as Recurring Subscription'**
  String get ledgerActionMakeSub;

  /// No description provided for @ledgerActionViewSub.
  ///
  /// In en, this message translates to:
  /// **'View Linked Subscription'**
  String get ledgerActionViewSub;

  /// No description provided for @ledgerBadgeReimbursablePending.
  ///
  /// In en, this message translates to:
  /// **'Reimbursable'**
  String get ledgerBadgeReimbursablePending;

  /// No description provided for @ledgerBadgeReimbursableLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked to Claim'**
  String get ledgerBadgeReimbursableLinked;

  /// No description provided for @ledgerBadgeFromLedger.
  ///
  /// In en, this message translates to:
  /// **'From Ledger'**
  String get ledgerBadgeFromLedger;

  /// No description provided for @ledgerEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No transactions this month'**
  String get ledgerEmptyTitle;

  /// No description provided for @ledgerEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Tap + to log an expense in 3 seconds with the built-in calculator.'**
  String get ledgerEmptyBody;

  /// No description provided for @ledgerEmptyCta.
  ///
  /// In en, this message translates to:
  /// **'Log First Entry'**
  String get ledgerEmptyCta;

  /// No description provided for @ledgerCalcClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get ledgerCalcClear;

  /// No description provided for @ledgerCalcBackspace.
  ///
  /// In en, this message translates to:
  /// **'Backspace'**
  String get ledgerCalcBackspace;

  /// No description provided for @ledgerCalcEvaluate.
  ///
  /// In en, this message translates to:
  /// **'Evaluate'**
  String get ledgerCalcEvaluate;

  /// No description provided for @ledgerCalcDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get ledgerCalcDone;

  /// No description provided for @ledgerCalcErrorPositive.
  ///
  /// In en, this message translates to:
  /// **'Total must be greater than 0'**
  String get ledgerCalcErrorPositive;

  /// No description provided for @ledgerCalcErrorOverflow.
  ///
  /// In en, this message translates to:
  /// **'Amount exceeds maximum limit'**
  String get ledgerCalcErrorOverflow;

  /// No description provided for @ledgerCatFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get ledgerCatFood;

  /// No description provided for @ledgerCatTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get ledgerCatTransport;

  /// No description provided for @ledgerCatShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get ledgerCatShopping;

  /// No description provided for @ledgerCatHousing.
  ///
  /// In en, this message translates to:
  /// **'Housing'**
  String get ledgerCatHousing;

  /// No description provided for @ledgerCatUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get ledgerCatUtilities;

  /// No description provided for @ledgerCatEntertainment.
  ///
  /// In en, this message translates to:
  /// **'Leisure'**
  String get ledgerCatEntertainment;

  /// No description provided for @ledgerCatHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get ledgerCatHealth;

  /// No description provided for @ledgerCatTelecom.
  ///
  /// In en, this message translates to:
  /// **'Telecom'**
  String get ledgerCatTelecom;

  /// No description provided for @ledgerCatClothing.
  ///
  /// In en, this message translates to:
  /// **'Apparel'**
  String get ledgerCatClothing;

  /// No description provided for @ledgerCatTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get ledgerCatTravel;

  /// No description provided for @ledgerCatEducation.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get ledgerCatEducation;

  /// No description provided for @ledgerCatSocial.
  ///
  /// In en, this message translates to:
  /// **'Gifts'**
  String get ledgerCatSocial;

  /// No description provided for @ledgerCatSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get ledgerCatSubscription;

  /// No description provided for @ledgerCatOtherExpense.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get ledgerCatOtherExpense;

  /// No description provided for @ledgerCatSalary.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get ledgerCatSalary;

  /// No description provided for @ledgerCatBonus.
  ///
  /// In en, this message translates to:
  /// **'Bonus'**
  String get ledgerCatBonus;

  /// No description provided for @ledgerCatReimbursement.
  ///
  /// In en, this message translates to:
  /// **'Reimbursed'**
  String get ledgerCatReimbursement;

  /// No description provided for @ledgerCatReimbursementIn.
  ///
  /// In en, this message translates to:
  /// **'Reimbursed'**
  String get ledgerCatReimbursementIn;

  /// No description provided for @ledgerCatInvestment.
  ///
  /// In en, this message translates to:
  /// **'Investments'**
  String get ledgerCatInvestment;

  /// No description provided for @ledgerCatPartTime.
  ///
  /// In en, this message translates to:
  /// **'Side Income'**
  String get ledgerCatPartTime;

  /// No description provided for @ledgerCatSideIncome.
  ///
  /// In en, this message translates to:
  /// **'Side Income'**
  String get ledgerCatSideIncome;

  /// No description provided for @ledgerCatOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'Other Income'**
  String get ledgerCatOtherIncome;

  /// No description provided for @ledgerAccountWechat.
  ///
  /// In en, this message translates to:
  /// **'WeChat Pay'**
  String get ledgerAccountWechat;

  /// No description provided for @ledgerAccountAlipay.
  ///
  /// In en, this message translates to:
  /// **'Alipay'**
  String get ledgerAccountAlipay;

  /// No description provided for @ledgerAccountBankCard.
  ///
  /// In en, this message translates to:
  /// **'Debit Card'**
  String get ledgerAccountBankCard;

  /// No description provided for @ledgerAccountCreditCard.
  ///
  /// In en, this message translates to:
  /// **'Credit Card'**
  String get ledgerAccountCreditCard;

  /// No description provided for @ledgerAccountCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get ledgerAccountCash;

  /// No description provided for @ledgerAccountOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get ledgerAccountOther;

  /// No description provided for @budgetSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly Budget'**
  String get budgetSettingTitle;

  /// No description provided for @budgetNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get budgetNotSet;

  /// No description provided for @budgetSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Set Monthly Budget'**
  String get budgetSheetTitle;

  /// No description provided for @budgetSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track personal spending pace with a live daily safe-spend meter.'**
  String get budgetSheetSubtitle;

  /// No description provided for @budgetAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly Limit'**
  String get budgetAmountLabel;

  /// No description provided for @budgetPresetsLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick Presets'**
  String get budgetPresetsLabel;

  /// No description provided for @budgetExcludeReimbursable.
  ///
  /// In en, this message translates to:
  /// **'Exclude company reimbursable spend'**
  String get budgetExcludeReimbursable;

  /// No description provided for @budgetRemainingSummary.
  ///
  /// In en, this message translates to:
  /// **'Left {amount} ({percent}% used)'**
  String budgetRemainingSummary(String amount, String percent);

  /// No description provided for @budgetOverSummary.
  ///
  /// In en, this message translates to:
  /// **'Over budget by {amount}'**
  String budgetOverSummary(String amount);

  /// No description provided for @budgetDailySafeSpend.
  ///
  /// In en, this message translates to:
  /// **'Safe: {amount}/day'**
  String budgetDailySafeSpend(String amount);

  /// No description provided for @budgetDailySafePreview.
  ///
  /// In en, this message translates to:
  /// **'{days} days left this month · Safe {amount}/day'**
  String budgetDailySafePreview(int days, String amount);

  /// No description provided for @budgetSetupPrompt.
  ///
  /// In en, this message translates to:
  /// **'Set a monthly budget to unlock Daily Safe Spend'**
  String get budgetSetupPrompt;

  /// No description provided for @budgetClearAction.
  ///
  /// In en, this message translates to:
  /// **'Remove Budget'**
  String get budgetClearAction;

  /// No description provided for @budgetSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Monthly budget set to {amount}'**
  String budgetSavedToast(String amount);

  /// No description provided for @chartAnalyticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Spending Analytics'**
  String get chartAnalyticsTitle;

  /// No description provided for @chartExpenseBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Expense Breakdown'**
  String get chartExpenseBreakdown;

  /// No description provided for @chartIncomeBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Income Breakdown'**
  String get chartIncomeBreakdown;

  /// No description provided for @chartDailyTrendTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Spending Trend'**
  String get chartDailyTrendTitle;

  /// No description provided for @chartSevenDayTitle.
  ///
  /// In en, this message translates to:
  /// **'7-Day Trend · Top Categories'**
  String get chartSevenDayTitle;

  /// No description provided for @chartViewAll.
  ///
  /// In en, this message translates to:
  /// **'View Charts'**
  String get chartViewAll;

  /// No description provided for @chartDailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Avg {amount}/d'**
  String chartDailyAverage(String amount);

  /// No description provided for @chartDayTooltip.
  ///
  /// In en, this message translates to:
  /// **'{date} · {amount} ({count})'**
  String chartDayTooltip(String date, String amount, int count);

  /// No description provided for @chartFixedVsFlexibleTitle.
  ///
  /// In en, this message translates to:
  /// **'Fixed Subscriptions vs Daily Spend'**
  String get chartFixedVsFlexibleTitle;

  /// No description provided for @chartFixedSubShare.
  ///
  /// In en, this message translates to:
  /// **'Fixed Subs {percent}% ({amount})'**
  String chartFixedSubShare(String percent, String amount);

  /// No description provided for @chartFlexibleSpendShare.
  ///
  /// In en, this message translates to:
  /// **'Daily Spend {percent}% ({amount})'**
  String chartFlexibleSpendShare(String percent, String amount);

  /// No description provided for @chartCategoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count} entries'**
  String chartCategoryCount(int count);

  /// No description provided for @chartEmptyState.
  ///
  /// In en, this message translates to:
  /// **'Add entries this month to see category & daily charts.'**
  String get chartEmptyState;

  /// No description provided for @a11yDonutSlice.
  ///
  /// In en, this message translates to:
  /// **'{category}, {amount}, {percent} percent'**
  String a11yDonutSlice(String category, String amount, String percent);

  /// No description provided for @a11yDailyBar.
  ///
  /// In en, this message translates to:
  /// **'{date}: {amount} spent'**
  String a11yDailyBar(String date, String amount);

  /// No description provided for @subLedgerDueBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} due subscriptions ready to log'**
  String subLedgerDueBannerTitle(int count);

  /// No description provided for @subLedgerDueBannerSub.
  ///
  /// In en, this message translates to:
  /// **'{summary} · Total {total}'**
  String subLedgerDueBannerSub(String summary, String total);

  /// No description provided for @subLedgerSyncAllCta.
  ///
  /// In en, this message translates to:
  /// **'Log All'**
  String get subLedgerSyncAllCta;

  /// No description provided for @subLedgerLogAndAdvance.
  ///
  /// In en, this message translates to:
  /// **'Charged · Log to Ledger'**
  String get subLedgerLogAndAdvance;

  /// No description provided for @subLedgerAdvanceOnly.
  ///
  /// In en, this message translates to:
  /// **'Advance Cycle Only (No Entry)'**
  String get subLedgerAdvanceOnly;

  /// No description provided for @subLedgerAlreadyLogged.
  ///
  /// In en, this message translates to:
  /// **'Logged This Cycle'**
  String get subLedgerAlreadyLogged;

  /// No description provided for @subLedgerLinkedBadge.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subLedgerLinkedBadge;

  /// No description provided for @subLedgerLoggedToast.
  ///
  /// In en, this message translates to:
  /// **'Logged {amount} & updated next renewal'**
  String subLedgerLoggedToast(String amount);

  /// No description provided for @subLedgerViewInLedger.
  ///
  /// In en, this message translates to:
  /// **'View Ledger'**
  String get subLedgerViewInLedger;

  /// No description provided for @subLedgerHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Logged Ledger History'**
  String get subLedgerHistoryTitle;

  /// No description provided for @subLedgerHistorySummary.
  ///
  /// In en, this message translates to:
  /// **'{count} entries · {total}'**
  String subLedgerHistorySummary(int count, String total);

  /// No description provided for @subLedgerHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No billing entries logged yet. Tap \"Charged · Log to Ledger\" to record and track.'**
  String get subLedgerHistoryEmpty;

  /// No description provided for @subLedgerSpendRatioPill.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of monthly spend'**
  String subLedgerSpendRatioPill(String percent);

  /// No description provided for @subLedgerCycleTag.
  ///
  /// In en, this message translates to:
  /// **'Cycle {date}'**
  String subLedgerCycleTag(String date);

  /// No description provided for @dashboardRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent Activity'**
  String get dashboardRecentActivity;

  /// No description provided for @dashboardViewLedger.
  ///
  /// In en, this message translates to:
  /// **'Open Ledger'**
  String get dashboardViewLedger;

  /// No description provided for @dashboardRecentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your latest ledger entries and claim updates appear here.'**
  String get dashboardRecentEmpty;

  /// No description provided for @settingsGroupWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Workspace & Budget'**
  String get settingsGroupWorkspace;

  /// No description provided for @settingsGroupAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Language'**
  String get settingsGroupAppearance;

  /// No description provided for @settingsGroupSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security & Local Backup'**
  String get settingsGroupSecurity;

  /// No description provided for @settingsGroupSystem.
  ///
  /// In en, this message translates to:
  /// **'Reminders & Help'**
  String get settingsGroupSystem;

  /// No description provided for @a11yQuickEntryLedger.
  ///
  /// In en, this message translates to:
  /// **'Quick add bookkeeping entry'**
  String get a11yQuickEntryLedger;

  /// No description provided for @billImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Bills'**
  String get billImportTitle;

  /// No description provided for @billImportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'WeChat Pay, Alipay & Bank statements'**
  String get billImportSubtitle;

  /// No description provided for @billImportEntryAction.
  ///
  /// In en, this message translates to:
  /// **'Import Bills'**
  String get billImportEntryAction;

  /// No description provided for @billImportQuickCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'Import WeChat / Alipay / Bank Bills'**
  String get billImportQuickCaptureTitle;

  /// No description provided for @billImportQuickCaptureSub.
  ///
  /// In en, this message translates to:
  /// **'Auto-parse CSV, XLSX & PDF offline with dedup'**
  String get billImportQuickCaptureSub;

  /// No description provided for @billImportSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bill Import & Batch History'**
  String get billImportSettingsTitle;

  /// No description provided for @billImportSettingsSub.
  ///
  /// In en, this message translates to:
  /// **'{count} import batches saved locally'**
  String billImportSettingsSub(int count);

  /// No description provided for @billImportPickFileCta.
  ///
  /// In en, this message translates to:
  /// **'Select Bill File (.csv / .xlsx / .pdf)'**
  String get billImportPickFileCta;

  /// No description provided for @billImportPickAnotherCta.
  ///
  /// In en, this message translates to:
  /// **'Choose Another File'**
  String get billImportPickAnotherCta;

  /// No description provided for @billImportOfflineBadge.
  ///
  /// In en, this message translates to:
  /// **'100% offline parsing · Files never leave your device'**
  String get billImportOfflineBadge;

  /// No description provided for @billImportGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'How to export WeChat, Alipay & Bank bills'**
  String get billImportGuideTitle;

  /// No description provided for @billImportGuideWechatTitle.
  ///
  /// In en, this message translates to:
  /// **'WeChat Pay'**
  String get billImportGuideWechatTitle;

  /// No description provided for @billImportGuideWechatSteps.
  ///
  /// In en, this message translates to:
  /// **'Me -> Services -> Wallet -> Bills -> FAQ -> Download Bill -> Personal Reconciliation -> Unzip emailed archive with password from WeChat Pay.'**
  String get billImportGuideWechatSteps;

  /// No description provided for @billImportGuideAlipayTitle.
  ///
  /// In en, this message translates to:
  /// **'Alipay'**
  String get billImportGuideAlipayTitle;

  /// No description provided for @billImportGuideAlipaySteps.
  ///
  /// In en, this message translates to:
  /// **'Me -> Bills -> ... -> Issue Transaction Statement -> Personal Reconciliation -> Unzip emailed archive with password from Alipay messages.'**
  String get billImportGuideAlipaySteps;

  /// No description provided for @billImportGuideBankTitle.
  ///
  /// In en, this message translates to:
  /// **'Bank & Credit Card Statements'**
  String get billImportGuideBankTitle;

  /// No description provided for @billImportGuideBankSteps.
  ///
  /// In en, this message translates to:
  /// **'Export CSV, XLSX, or PDF statements from CMB, ICBC, CCB, ABC, BOC, BoCom, Bank of Chengdu, or any bank app. Multi-page PDFs and GBK/UTF-8 files are parsed 100% offline.'**
  String get billImportGuideBankSteps;

  /// No description provided for @billImportGuideZipTip.
  ///
  /// In en, this message translates to:
  /// **'Tip: Unzip emailed .zip archives with the password from WeChat/Alipay first, then pick the .csv or .xlsx file.'**
  String get billImportGuideZipTip;

  /// No description provided for @billImportSourceWechat.
  ///
  /// In en, this message translates to:
  /// **'WeChat Pay'**
  String get billImportSourceWechat;

  /// No description provided for @billImportSourceAlipay.
  ///
  /// In en, this message translates to:
  /// **'Alipay'**
  String get billImportSourceAlipay;

  /// No description provided for @billImportSourceCmb.
  ///
  /// In en, this message translates to:
  /// **'China Merchants Bank'**
  String get billImportSourceCmb;

  /// No description provided for @billImportSourceIcbc.
  ///
  /// In en, this message translates to:
  /// **'ICBC'**
  String get billImportSourceIcbc;

  /// No description provided for @billImportSourceCcb.
  ///
  /// In en, this message translates to:
  /// **'CCB'**
  String get billImportSourceCcb;

  /// No description provided for @billImportSourceAbc.
  ///
  /// In en, this message translates to:
  /// **'ABC'**
  String get billImportSourceAbc;

  /// No description provided for @billImportSourceBoc.
  ///
  /// In en, this message translates to:
  /// **'Bank of China'**
  String get billImportSourceBoc;

  /// No description provided for @billImportSourceBocom.
  ///
  /// In en, this message translates to:
  /// **'Bank of Communications'**
  String get billImportSourceBocom;

  /// No description provided for @billImportSourceBankGeneric.
  ///
  /// In en, this message translates to:
  /// **'Bank Statement'**
  String get billImportSourceBankGeneric;

  /// No description provided for @billImportTabReady.
  ///
  /// In en, this message translates to:
  /// **'Ready ({count})'**
  String billImportTabReady(int count);

  /// No description provided for @billImportTabDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicates ({count})'**
  String billImportTabDuplicate(int count);

  /// No description provided for @billImportTabSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped ({count})'**
  String billImportTabSkipped(int count);

  /// No description provided for @billImportSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get billImportSelectAll;

  /// No description provided for @billImportDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get billImportDeselectAll;

  /// No description provided for @billImportFilterNeedsReview.
  ///
  /// In en, this message translates to:
  /// **'Needs Review'**
  String get billImportFilterNeedsReview;

  /// No description provided for @billImportEmptyTab.
  ///
  /// In en, this message translates to:
  /// **'No entries in this tab'**
  String get billImportEmptyTab;

  /// No description provided for @billImportCommitCta.
  ///
  /// In en, this message translates to:
  /// **'Import {count} Entries'**
  String billImportCommitCta(int count);

  /// No description provided for @billImportSelectedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} selected · Expense {expense}'**
  String billImportSelectedSummary(int count, String expense);

  /// No description provided for @billImportPreviewExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense to Import'**
  String get billImportPreviewExpense;

  /// No description provided for @billImportPreviewIncome.
  ///
  /// In en, this message translates to:
  /// **'Income to Import'**
  String get billImportPreviewIncome;

  /// No description provided for @billImportDateRange.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String billImportDateRange(String start, String end);

  /// No description provided for @billImportRowMeta.
  ///
  /// In en, this message translates to:
  /// **'{date} · {account}'**
  String billImportRowMeta(String date, String account);

  /// No description provided for @billImportEditCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Change Category'**
  String get billImportEditCategoryTitle;

  /// No description provided for @billImportParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing bill offline...'**
  String get billImportParsing;

  /// No description provided for @billImportParsingPdfProgress.
  ///
  /// In en, this message translates to:
  /// **'Reading PDF page {current} of {total}...'**
  String billImportParsingPdfProgress(int current, int total);

  /// No description provided for @billImportParsingPdfPage.
  ///
  /// In en, this message translates to:
  /// **'Reading PDF page {current}...'**
  String billImportParsingPdfPage(int current);

  /// No description provided for @billImportImporting.
  ///
  /// In en, this message translates to:
  /// **'Importing entries...'**
  String get billImportImporting;

  /// No description provided for @billImportSkipNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral transfer'**
  String get billImportSkipNeutral;

  /// No description provided for @billImportSkipInternal.
  ///
  /// In en, this message translates to:
  /// **'Internal transfer / card repayment'**
  String get billImportSkipInternal;

  /// No description provided for @billImportSkipRefundedClosed.
  ///
  /// In en, this message translates to:
  /// **'Full refund or closed order'**
  String get billImportSkipRefundedClosed;

  /// No description provided for @billImportSkipRefundRow.
  ///
  /// In en, this message translates to:
  /// **'Refund entry'**
  String get billImportSkipRefundRow;

  /// No description provided for @billImportSkipInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid date or zero amount'**
  String get billImportSkipInvalid;

  /// No description provided for @billImportDupExactId.
  ///
  /// In en, this message translates to:
  /// **'Already imported (exact order ID)'**
  String get billImportDupExactId;

  /// No description provided for @billImportDupFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Already imported (exact match)'**
  String get billImportDupFingerprint;

  /// No description provided for @billImportDupInFile.
  ///
  /// In en, this message translates to:
  /// **'Duplicate row inside file'**
  String get billImportDupInFile;

  /// No description provided for @billImportDupCrossSource.
  ///
  /// In en, this message translates to:
  /// **'Likely duplicate of {source} bill'**
  String billImportDupCrossSource(String source);

  /// No description provided for @billImportDupManualMatch.
  ///
  /// In en, this message translates to:
  /// **'Likely duplicate of manual entry'**
  String get billImportDupManualMatch;

  /// No description provided for @billImportWarnPartialRefund.
  ///
  /// In en, this message translates to:
  /// **'Net after partial refund'**
  String get billImportWarnPartialRefund;

  /// No description provided for @billImportWarnFallbackCurrency.
  ///
  /// In en, this message translates to:
  /// **'Default currency applied'**
  String get billImportWarnFallbackCurrency;

  /// No description provided for @billImportWarnCreditCardSign.
  ///
  /// In en, this message translates to:
  /// **'Credit card sign rule applied'**
  String get billImportWarnCreditCardSign;

  /// No description provided for @billImportSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Complete'**
  String get billImportSummaryTitle;

  /// No description provided for @billImportSummaryStats.
  ///
  /// In en, this message translates to:
  /// **'Imported {imported} · Skipped {skipped} · Duplicates {duplicates}'**
  String billImportSummaryStats(int imported, int skipped, int duplicates);

  /// No description provided for @billImportViewLedgerCta.
  ///
  /// In en, this message translates to:
  /// **'View in Ledger'**
  String get billImportViewLedgerCta;

  /// No description provided for @billImportUndoBatchCta.
  ///
  /// In en, this message translates to:
  /// **'Undo This Import'**
  String get billImportUndoBatchCta;

  /// No description provided for @billImportUndoConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo Import Batch?'**
  String get billImportUndoConfirmTitle;

  /// No description provided for @billImportUndoConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This will remove all {count} transactions imported from \"{filename}\". Linked claims and subscriptions will remain intact.'**
  String billImportUndoConfirmBody(int count, String filename);

  /// No description provided for @billImportUndoSuccessToast.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} imported transactions'**
  String billImportUndoSuccessToast(int count);

  /// No description provided for @billImportLatentSubTitle.
  ///
  /// In en, this message translates to:
  /// **'Found {count} Possible Auto-Renewals'**
  String billImportLatentSubTitle(int count);

  /// No description provided for @billImportLatentSubSub.
  ///
  /// In en, this message translates to:
  /// **'Recurring monthly charges detected in your bills'**
  String get billImportLatentSubSub;

  /// No description provided for @billImportLatentSubMeta.
  ///
  /// In en, this message translates to:
  /// **'{months} charges · Day {day} · {amount}'**
  String billImportLatentSubMeta(int months, int day, String amount);

  /// No description provided for @billImportLatentSubAddCta.
  ///
  /// In en, this message translates to:
  /// **'Add to Radar'**
  String get billImportLatentSubAddCta;

  /// No description provided for @billImportLatentSubAdded.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get billImportLatentSubAdded;

  /// No description provided for @billImportHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Batch History'**
  String get billImportHistoryTitle;

  /// No description provided for @billImportHistoryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Batch History'**
  String get billImportHistoryTooltip;

  /// No description provided for @billImportRecentBatches.
  ///
  /// In en, this message translates to:
  /// **'Recent Import Batches'**
  String get billImportRecentBatches;

  /// No description provided for @billImportHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bill imports yet. Import WeChat, Alipay, or bank CSV/XLSX/PDF statements in one tap.'**
  String get billImportHistoryEmpty;

  /// No description provided for @billImportHistoryUndoAction.
  ///
  /// In en, this message translates to:
  /// **'Undo Batch'**
  String get billImportHistoryUndoAction;

  /// No description provided for @billImportHistoryBatchStats.
  ///
  /// In en, this message translates to:
  /// **'{imported} imported · {skipped} skipped · {duplicates} dup'**
  String billImportHistoryBatchStats(int imported, int skipped, int duplicates);

  /// No description provided for @billImportManualMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Map Columns Manually'**
  String get billImportManualMapTitle;

  /// No description provided for @billImportManualMapSub.
  ///
  /// In en, this message translates to:
  /// **'Unrecognized bank template. Select which columns contain the date and amount.'**
  String get billImportManualMapSub;

  /// No description provided for @billImportManualMapHeaderRow.
  ///
  /// In en, this message translates to:
  /// **'Header Row'**
  String get billImportManualMapHeaderRow;

  /// No description provided for @billImportManualMapDateCol.
  ///
  /// In en, this message translates to:
  /// **'Date Column'**
  String get billImportManualMapDateCol;

  /// No description provided for @billImportManualMapAmountModeSingle.
  ///
  /// In en, this message translates to:
  /// **'Single Amount Column'**
  String get billImportManualMapAmountModeSingle;

  /// No description provided for @billImportManualMapAmountModeSplit.
  ///
  /// In en, this message translates to:
  /// **'Split Debit / Credit'**
  String get billImportManualMapAmountModeSplit;

  /// No description provided for @billImportManualMapAmountCol.
  ///
  /// In en, this message translates to:
  /// **'Amount Column'**
  String get billImportManualMapAmountCol;

  /// No description provided for @billImportManualMapDebitCol.
  ///
  /// In en, this message translates to:
  /// **'Expense / Debit Column'**
  String get billImportManualMapDebitCol;

  /// No description provided for @billImportManualMapCreditCol.
  ///
  /// In en, this message translates to:
  /// **'Income / Credit Column'**
  String get billImportManualMapCreditCol;

  /// No description provided for @billImportManualMapMerchantCol.
  ///
  /// In en, this message translates to:
  /// **'Merchant / Summary Column'**
  String get billImportManualMapMerchantCol;

  /// No description provided for @billImportManualMapNotesCol.
  ///
  /// In en, this message translates to:
  /// **'Notes Column (Optional)'**
  String get billImportManualMapNotesCol;

  /// No description provided for @billImportManualMapCurrencyCol.
  ///
  /// In en, this message translates to:
  /// **'Currency Column (Optional)'**
  String get billImportManualMapCurrencyCol;

  /// No description provided for @billImportManualMapPreviewSample.
  ///
  /// In en, this message translates to:
  /// **'Sample Rows Preview'**
  String get billImportManualMapPreviewSample;

  /// No description provided for @billImportManualMapNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get billImportManualMapNone;

  /// No description provided for @billImportManualMapCreditCardSign.
  ///
  /// In en, this message translates to:
  /// **'Positive numbers are expenses (Credit Card)'**
  String get billImportManualMapCreditCardSign;

  /// No description provided for @billImportManualMapApplyCta.
  ///
  /// In en, this message translates to:
  /// **'Apply & Parse'**
  String get billImportManualMapApplyCta;

  /// No description provided for @billImportErrZipArchive.
  ///
  /// In en, this message translates to:
  /// **'Please extract the .zip archive first (using the password from WeChat/Alipay), then select the .csv or .xlsx file.'**
  String get billImportErrZipArchive;

  /// No description provided for @billImportErrLegacyXls.
  ///
  /// In en, this message translates to:
  /// **'Legacy .xls or password-protected spreadsheets are unsupported. Please re-save as unencrypted .xlsx or .csv.'**
  String get billImportErrLegacyXls;

  /// No description provided for @billImportErrCorrupted.
  ///
  /// In en, this message translates to:
  /// **'Could not read this file. Please verify it is a valid CSV, XLSX, or unencrypted PDF statement.'**
  String get billImportErrCorrupted;

  /// No description provided for @billImportErrEmpty.
  ///
  /// In en, this message translates to:
  /// **'This file contains no readable transactions.'**
  String get billImportErrEmpty;

  /// No description provided for @billImportErrTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File exceeds the 20 MB / 50,000-row local import limit. Please export a shorter date range.'**
  String get billImportErrTooLarge;

  /// No description provided for @billImportErrUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Unsupported file format. Please select a .csv, .xlsx, or .pdf statement.'**
  String get billImportErrUnsupported;

  /// No description provided for @billImportErrUnrecognizedHeaders.
  ///
  /// In en, this message translates to:
  /// **'Could not detect columns automatically. Please map columns manually.'**
  String get billImportErrUnrecognizedHeaders;

  /// No description provided for @billImportErrBatchNotFound.
  ///
  /// In en, this message translates to:
  /// **'Import batch not found or already undone.'**
  String get billImportErrBatchNotFound;

  /// No description provided for @radarCalendarTabLabel.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get radarCalendarTabLabel;

  /// No description provided for @radarCalendarLegendNoSpend.
  ///
  /// In en, this message translates to:
  /// **'No spend'**
  String get radarCalendarLegendNoSpend;

  /// No description provided for @radarCalendarLegendSafeDay.
  ///
  /// In en, this message translates to:
  /// **'Safe day'**
  String get radarCalendarLegendSafeDay;

  /// No description provided for @radarCalendarLegendOverPace.
  ///
  /// In en, this message translates to:
  /// **'Over pace'**
  String get radarCalendarLegendOverPace;

  /// No description provided for @radarCalendarLegendSubDue.
  ///
  /// In en, this message translates to:
  /// **'Sub due'**
  String get radarCalendarLegendSubDue;

  /// No description provided for @radarCalendarLegendClaim.
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get radarCalendarLegendClaim;

  /// No description provided for @radarCalendarWeekdayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get radarCalendarWeekdayMon;

  /// No description provided for @radarCalendarWeekdayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get radarCalendarWeekdayTue;

  /// No description provided for @radarCalendarWeekdayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get radarCalendarWeekdayWed;

  /// No description provided for @radarCalendarWeekdayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get radarCalendarWeekdayThu;

  /// No description provided for @radarCalendarWeekdayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get radarCalendarWeekdayFri;

  /// No description provided for @radarCalendarWeekdaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get radarCalendarWeekdaySat;

  /// No description provided for @radarCalendarWeekdaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get radarCalendarWeekdaySun;

  /// No description provided for @radarCalendarSafeDaysPill.
  ///
  /// In en, this message translates to:
  /// **'{count} safe days'**
  String radarCalendarSafeDaysPill(int count);

  /// No description provided for @radarCalendarNoSpendDaysPill.
  ///
  /// In en, this message translates to:
  /// **'{count} no-spend'**
  String radarCalendarNoSpendDaysPill(int count);

  /// No description provided for @radarCalendarStreakPill.
  ///
  /// In en, this message translates to:
  /// **'{days}-day streak'**
  String radarCalendarStreakPill(int days);

  /// No description provided for @radarCalendarDailyPaceHint.
  ///
  /// In en, this message translates to:
  /// **'Daily cap {amount}'**
  String radarCalendarDailyPaceHint(String amount);

  /// No description provided for @radarCalendarTodayBadge.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get radarCalendarTodayBadge;

  /// No description provided for @radarCalendarDaySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'{date} Summary'**
  String radarCalendarDaySheetTitle(String date);

  /// No description provided for @radarCalendarDayExpenseLabel.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get radarCalendarDayExpenseLabel;

  /// No description provided for @radarCalendarDayIncomeLabel.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get radarCalendarDayIncomeLabel;

  /// No description provided for @radarCalendarDayNetLabel.
  ///
  /// In en, this message translates to:
  /// **'Personal Net'**
  String get radarCalendarDayNetLabel;

  /// No description provided for @radarCalendarDayEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No entries on this day'**
  String get radarCalendarDayEmptyTitle;

  /// No description provided for @radarCalendarDayEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Tap below to backfill a transaction for this date.'**
  String get radarCalendarDayEmptySub;

  /// No description provided for @radarCalendarBackfillCta.
  ///
  /// In en, this message translates to:
  /// **'Backfill This Day'**
  String get radarCalendarBackfillCta;

  /// No description provided for @radarCalendarMarkerSubLabel.
  ///
  /// In en, this message translates to:
  /// **'Sub due'**
  String get radarCalendarMarkerSubLabel;

  /// No description provided for @radarCalendarMarkerClaimLabel.
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get radarCalendarMarkerClaimLabel;

  /// No description provided for @radarCalendarSubEventsHeader.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions on This Day'**
  String get radarCalendarSubEventsHeader;

  /// No description provided for @radarCalendarClaimEventsHeader.
  ///
  /// In en, this message translates to:
  /// **'Claim Milestones'**
  String get radarCalendarClaimEventsHeader;

  /// No description provided for @radarCalendarTransactionsHeader.
  ///
  /// In en, this message translates to:
  /// **'Ledger Entries ({count})'**
  String radarCalendarTransactionsHeader(int count);

  /// No description provided for @radarCalendarClaimEventDeadline.
  ///
  /// In en, this message translates to:
  /// **'Submission Deadline'**
  String get radarCalendarClaimEventDeadline;

  /// No description provided for @radarCalendarClaimEventReimbursed.
  ///
  /// In en, this message translates to:
  /// **'Reimbursed'**
  String get radarCalendarClaimEventReimbursed;

  /// No description provided for @radarCalendarSubEventLogged.
  ///
  /// In en, this message translates to:
  /// **'Logged'**
  String get radarCalendarSubEventLogged;

  /// No description provided for @radarCalendarSubEventScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get radarCalendarSubEventScheduled;

  /// No description provided for @radarCalendarSubEventTrial.
  ///
  /// In en, this message translates to:
  /// **'Trial Ends'**
  String get radarCalendarSubEventTrial;

  /// No description provided for @a11yRadarCalendarCell.
  ///
  /// In en, this message translates to:
  /// **'{date}, spent {expense}, income {income}'**
  String a11yRadarCalendarCell(String date, String expense, String income);

  /// No description provided for @shieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly Goals'**
  String get shieldTitle;

  /// No description provided for @shieldSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Total Value Rescued'**
  String get shieldSubtitle;

  /// No description provided for @shieldHeroCaption.
  ///
  /// In en, this message translates to:
  /// **'100% derived offline from recovered claims, cancelled renewals & budget'**
  String get shieldHeroCaption;

  /// No description provided for @shieldBreakdownClaims.
  ///
  /// In en, this message translates to:
  /// **'Claims Recovered'**
  String get shieldBreakdownClaims;

  /// No description provided for @shieldBreakdownSubs.
  ///
  /// In en, this message translates to:
  /// **'Cancelled Subs Saved'**
  String get shieldBreakdownSubs;

  /// No description provided for @shieldBreakdownBudget.
  ///
  /// In en, this message translates to:
  /// **'Budget Remaining'**
  String get shieldBreakdownBudget;

  /// No description provided for @shieldEntryCta.
  ///
  /// In en, this message translates to:
  /// **'Shield & Receipt'**
  String get shieldEntryCta;

  /// No description provided for @shieldMonthlyReceiptCta.
  ///
  /// In en, this message translates to:
  /// **'Monthly Receipt'**
  String get shieldMonthlyReceiptCta;

  /// No description provided for @shieldEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Log expenses, cancel an unwanted renewal, or mark a claim reimbursed to grow your Shield.'**
  String get shieldEmptyHint;

  /// No description provided for @shieldBadgesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Guard Badges ({unlocked}/{total})'**
  String shieldBadgesSectionTitle(int unlocked, int total);

  /// No description provided for @shieldBadgeUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get shieldBadgeUnlocked;

  /// No description provided for @shieldBadgeLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get shieldBadgeLocked;

  /// No description provided for @shieldBadgeProgress.
  ///
  /// In en, this message translates to:
  /// **'{current}/{target}'**
  String shieldBadgeProgress(int current, int target);

  /// No description provided for @shieldBadgeTrialSlayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Trial Slayer'**
  String get shieldBadgeTrialSlayerTitle;

  /// No description provided for @shieldBadgeTrialSlayerDesc.
  ///
  /// In en, this message translates to:
  /// **'Cancel at least 1 free trial before renewal'**
  String get shieldBadgeTrialSlayerDesc;

  /// No description provided for @shieldBadgeGhostHunterTitle.
  ///
  /// In en, this message translates to:
  /// **'Ghost Sub Hunter'**
  String get shieldBadgeGhostHunterTitle;

  /// No description provided for @shieldBadgeGhostHunterDesc.
  ///
  /// In en, this message translates to:
  /// **'Cancel at least 1 recurring subscription'**
  String get shieldBadgeGhostHunterDesc;

  /// No description provided for @shieldBadgeOnTimeClaimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Zero-Leak Claimer'**
  String get shieldBadgeOnTimeClaimerTitle;

  /// No description provided for @shieldBadgeOnTimeClaimerDesc.
  ///
  /// In en, this message translates to:
  /// **'Complete at least 1 reimbursed claim project'**
  String get shieldBadgeOnTimeClaimerDesc;

  /// No description provided for @shieldBadgeSevenDayGuardianTitle.
  ///
  /// In en, this message translates to:
  /// **'7-Day Guardian'**
  String get shieldBadgeSevenDayGuardianTitle;

  /// No description provided for @shieldBadgeSevenDayGuardianDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep 7 consecutive budget-safe days'**
  String get shieldBadgeSevenDayGuardianDesc;

  /// No description provided for @shieldBadgeBillDetectiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Bill Detective'**
  String get shieldBadgeBillDetectiveTitle;

  /// No description provided for @shieldBadgeBillDetectiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Import at least 1 WeChat, Alipay, or bank statement'**
  String get shieldBadgeBillDetectiveDesc;

  /// No description provided for @shieldBadgeLedgerStarterTitle.
  ///
  /// In en, this message translates to:
  /// **'Ledger Pioneer'**
  String get shieldBadgeLedgerStarterTitle;

  /// No description provided for @shieldBadgeLedgerStarterDesc.
  ///
  /// In en, this message translates to:
  /// **'Record at least 10 ledger transactions'**
  String get shieldBadgeLedgerStarterDesc;

  /// No description provided for @shieldGradeMaster.
  ///
  /// In en, this message translates to:
  /// **'S · Vault Guardian'**
  String get shieldGradeMaster;

  /// No description provided for @shieldGradeSteady.
  ///
  /// In en, this message translates to:
  /// **'A · Steady Saver'**
  String get shieldGradeSteady;

  /// No description provided for @shieldGradeAlert.
  ///
  /// In en, this message translates to:
  /// **'B · Watchful'**
  String get shieldGradeAlert;

  /// No description provided for @shieldGradeStarter.
  ///
  /// In en, this message translates to:
  /// **'C · Getting Started'**
  String get shieldGradeStarter;

  /// No description provided for @receiptCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly Guard Receipt'**
  String get receiptCardTitle;

  /// No description provided for @receiptCardStoreHeader.
  ///
  /// In en, this message translates to:
  /// **'COINPOUCH · LOCAL ENCRYPTED RECEIPT'**
  String get receiptCardStoreHeader;

  /// No description provided for @receiptCardPeriodLabel.
  ///
  /// In en, this message translates to:
  /// **'PERIOD {period}'**
  String receiptCardPeriodLabel(String period);

  /// No description provided for @receiptCardMaskToggle.
  ///
  /// In en, this message translates to:
  /// **'Mask Amounts'**
  String get receiptCardMaskToggle;

  /// No description provided for @receiptCardMaskedValue.
  ///
  /// In en, this message translates to:
  /// **'••••'**
  String get receiptCardMaskedValue;

  /// No description provided for @receiptCardRowPersonalNet.
  ///
  /// In en, this message translates to:
  /// **'Personal Net Spend'**
  String get receiptCardRowPersonalNet;

  /// No description provided for @receiptCardRowTotalIncome.
  ///
  /// In en, this message translates to:
  /// **'Total Income'**
  String get receiptCardRowTotalIncome;

  /// No description provided for @receiptCardRowClaimsRecovered.
  ///
  /// In en, this message translates to:
  /// **'Claims Recovered'**
  String get receiptCardRowClaimsRecovered;

  /// No description provided for @receiptCardRowSubsSaved.
  ///
  /// In en, this message translates to:
  /// **'Subs Intercepted'**
  String get receiptCardRowSubsSaved;

  /// No description provided for @receiptCardRowSafeDays.
  ///
  /// In en, this message translates to:
  /// **'Budget-Safe Days'**
  String get receiptCardRowSafeDays;

  /// No description provided for @receiptCardSafeDaysValue.
  ///
  /// In en, this message translates to:
  /// **'{safe}/{total} days'**
  String receiptCardSafeDaysValue(int safe, int total);

  /// No description provided for @receiptCardRowTopCategory.
  ///
  /// In en, this message translates to:
  /// **'Top Spend Category'**
  String get receiptCardRowTopCategory;

  /// No description provided for @receiptCardTopCategoryNone.
  ///
  /// In en, this message translates to:
  /// **'None yet'**
  String get receiptCardTopCategoryNone;

  /// No description provided for @receiptCardRowGrade.
  ///
  /// In en, this message translates to:
  /// **'Guard Rating'**
  String get receiptCardRowGrade;

  /// No description provided for @receiptCardTotalRescuedLabel.
  ///
  /// In en, this message translates to:
  /// **'TOTAL RESCUED'**
  String get receiptCardTotalRescuedLabel;

  /// No description provided for @receiptCardFooterMotto.
  ///
  /// In en, this message translates to:
  /// **'100% on-device encrypted · Guard every cent'**
  String get receiptCardFooterMotto;

  /// No description provided for @receiptCardShareCta.
  ///
  /// In en, this message translates to:
  /// **'Share Receipt Image'**
  String get receiptCardShareCta;

  /// No description provided for @receiptCardSharingCta.
  ///
  /// In en, this message translates to:
  /// **'Rendering receipt...'**
  String get receiptCardSharingCta;

  /// No description provided for @receiptCardShareSubject.
  ///
  /// In en, this message translates to:
  /// **'CoinPouch Monthly Receipt ({period})'**
  String receiptCardShareSubject(String period);

  /// No description provided for @receiptCardShareError.
  ///
  /// In en, this message translates to:
  /// **'Could not export receipt image. Please try again.'**
  String get receiptCardShareError;

  /// No description provided for @receiptCardEmptyNote.
  ///
  /// In en, this message translates to:
  /// **'Add entries this month to populate your receipt summary.'**
  String get receiptCardEmptyNote;

  /// No description provided for @claimReimbursedCelebration.
  ///
  /// In en, this message translates to:
  /// **'Recovered {amount}!'**
  String claimReimbursedCelebration(String amount);

  /// No description provided for @claimReimbursedCelebrationSub.
  ///
  /// In en, this message translates to:
  /// **'Added to your CoinPouch Shield'**
  String get claimReimbursedCelebrationSub;

  /// No description provided for @settingsShieldEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Monthly Goals & Receipt'**
  String get settingsShieldEntryTitle;

  /// No description provided for @settingsShieldEntrySub.
  ///
  /// In en, this message translates to:
  /// **'Track monthly habits, progress bars & monthly thermal receipt'**
  String get settingsShieldEntrySub;

  /// No description provided for @settingsVersionValue.
  ///
  /// In en, this message translates to:
  /// **'v{version} (Build {build})'**
  String settingsVersionValue(String version, String build);

  /// No description provided for @dashboardShieldBannerAction.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get dashboardShieldBannerAction;

  /// No description provided for @ledgerSavedChip.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get ledgerSavedChip;

  /// No description provided for @piggyTitle.
  ///
  /// In en, this message translates to:
  /// **'Piggy Bank'**
  String get piggyTitle;

  /// No description provided for @piggySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Watch every little saving grow'**
  String get piggySubtitle;

  /// No description provided for @piggyTotalSaved.
  ///
  /// In en, this message translates to:
  /// **'Total Saved in Jars'**
  String get piggyTotalSaved;

  /// No description provided for @piggyJarCount.
  ///
  /// In en, this message translates to:
  /// **'{count} jars'**
  String piggyJarCount(int count);

  /// No description provided for @piggyNewJar.
  ///
  /// In en, this message translates to:
  /// **'New Jar'**
  String get piggyNewJar;

  /// No description provided for @piggyEditJar.
  ///
  /// In en, this message translates to:
  /// **'Edit Jar'**
  String get piggyEditJar;

  /// No description provided for @piggyJarNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Jar Name'**
  String get piggyJarNameLabel;

  /// No description provided for @piggyJarNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Travel Fund, Emergency'**
  String get piggyJarNameHint;

  /// No description provided for @piggyJarTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal Amount (Optional)'**
  String get piggyJarTargetLabel;

  /// No description provided for @piggyDepositAction.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get piggyDepositAction;

  /// No description provided for @piggySpendAction.
  ///
  /// In en, this message translates to:
  /// **'Spend'**
  String get piggySpendAction;

  /// No description provided for @piggyWithdrawAction.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get piggyWithdrawAction;

  /// No description provided for @piggyAlsoLogExpense.
  ///
  /// In en, this message translates to:
  /// **'Also record as daily expense'**
  String get piggyAlsoLogExpense;

  /// No description provided for @piggyBalanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get piggyBalanceLabel;

  /// No description provided for @piggyGoalReached.
  ///
  /// In en, this message translates to:
  /// **'Goal reached!'**
  String get piggyGoalReached;

  /// No description provided for @piggyGoalProgress.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of goal'**
  String piggyGoalProgress(int percent);

  /// No description provided for @piggyNoGoalSet.
  ///
  /// In en, this message translates to:
  /// **'Flexible saving'**
  String get piggyNoGoalSet;

  /// No description provided for @piggyHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Jar Activity'**
  String get piggyHistoryTitle;

  /// No description provided for @piggyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No savings jars yet'**
  String get piggyEmptyTitle;

  /// No description provided for @piggyEmptyDesc.
  ///
  /// In en, this message translates to:
  /// **'Create a jar or import Alipay/bank statements to auto-detect savings'**
  String get piggyEmptyDesc;

  /// No description provided for @piggyDepositTitle.
  ///
  /// In en, this message translates to:
  /// **'Deposit to Jar'**
  String get piggyDepositTitle;

  /// No description provided for @piggySpendTitle.
  ///
  /// In en, this message translates to:
  /// **'Spend from Jar'**
  String get piggySpendTitle;

  /// No description provided for @piggyWithdrawTitle.
  ///
  /// In en, this message translates to:
  /// **'Withdraw from Jar'**
  String get piggyWithdrawTitle;

  /// No description provided for @piggyAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get piggyAmountLabel;

  /// No description provided for @piggyNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (Optional)'**
  String get piggyNoteLabel;

  /// No description provided for @piggyCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Expense Category'**
  String get piggyCategoryLabel;

  /// No description provided for @piggyDepositSuccess.
  ///
  /// In en, this message translates to:
  /// **'Deposited {amount} to {jar}'**
  String piggyDepositSuccess(String amount, String jar);

  /// No description provided for @piggySpendSuccess.
  ///
  /// In en, this message translates to:
  /// **'Spent {amount} from {jar}'**
  String piggySpendSuccess(String amount, String jar);

  /// No description provided for @piggyWithdrawSuccess.
  ///
  /// In en, this message translates to:
  /// **'Withdrew {amount} from {jar}'**
  String piggyWithdrawSuccess(String amount, String jar);

  /// No description provided for @piggyInsufficientBalance.
  ///
  /// In en, this message translates to:
  /// **'Insufficient jar balance'**
  String get piggyInsufficientBalance;

  /// No description provided for @piggyDeleteJar.
  ///
  /// In en, this message translates to:
  /// **'Delete Jar'**
  String get piggyDeleteJar;

  /// No description provided for @piggyDeleteJarConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{jar}\" and its jar history?'**
  String piggyDeleteJarConfirm(String jar);

  /// No description provided for @piggyKindDeposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get piggyKindDeposit;

  /// No description provided for @piggyKindSpend.
  ///
  /// In en, this message translates to:
  /// **'Spend'**
  String get piggyKindSpend;

  /// No description provided for @piggyKindWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get piggyKindWithdraw;

  /// No description provided for @piggyDefaultJarName.
  ///
  /// In en, this message translates to:
  /// **'Main Jar'**
  String get piggyDefaultJarName;

  /// No description provided for @piggyBillDetectedBanner.
  ///
  /// In en, this message translates to:
  /// **'Auto-detected {count} piggy-bank items ({deposits} deposits · {outflows} out)'**
  String piggyBillDetectedBanner(int count, int deposits, int outflows);

  /// No description provided for @piggyBadgeTag.
  ///
  /// In en, this message translates to:
  /// **'Piggy Bank'**
  String get piggyBadgeTag;

  /// No description provided for @piggyQuickEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Piggy Bank'**
  String get piggyQuickEntryTitle;

  /// No description provided for @piggyQuickEntrySub.
  ///
  /// In en, this message translates to:
  /// **'Manage savings jars & goals'**
  String get piggyQuickEntrySub;

  /// No description provided for @freeRecordTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Note'**
  String get freeRecordTitle;

  /// No description provided for @freeRecordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Type amount or \"Lunch 25\" to log'**
  String get freeRecordSubtitle;

  /// No description provided for @freeRecordInputHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Coffee 18.5 or just 18.5'**
  String get freeRecordInputHint;

  /// No description provided for @freeRecordSubmit.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get freeRecordSubmit;

  /// No description provided for @freeRecordOpenCalculator.
  ///
  /// In en, this message translates to:
  /// **'Keypad'**
  String get freeRecordOpenCalculator;

  /// No description provided for @freeRecordQuickRecorded.
  ///
  /// In en, this message translates to:
  /// **'Logged: {merchant} {amount}'**
  String freeRecordQuickRecorded(String merchant, String amount);

  /// No description provided for @freeRecordInvalidInput.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount, e.g. \"Lunch 25\"'**
  String get freeRecordInvalidInput;

  /// No description provided for @freeRecordEntrySub.
  ///
  /// In en, this message translates to:
  /// **'Log expenses or income in one tap'**
  String get freeRecordEntrySub;

  /// No description provided for @flowCalendarTab.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get flowCalendarTab;

  /// No description provided for @flowCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Cashflow Calendar'**
  String get flowCalendarTitle;

  /// No description provided for @flowCalendarExpenseLegend.
  ///
  /// In en, this message translates to:
  /// **'Expense light→deep'**
  String get flowCalendarExpenseLegend;

  /// No description provided for @flowCalendarIncomeLegend.
  ///
  /// In en, this message translates to:
  /// **'Income light→deep'**
  String get flowCalendarIncomeLegend;

  /// No description provided for @flowCalendarDayNet.
  ///
  /// In en, this message translates to:
  /// **'Day Net'**
  String get flowCalendarDayNet;

  /// No description provided for @flowCalendarJumpAction.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get flowCalendarJumpAction;

  /// No description provided for @chartTapToExpandHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a category to expand items'**
  String get chartTapToExpandHint;

  /// No description provided for @chartItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String chartItemCount(int count);

  /// No description provided for @chartNoCategoryItems.
  ///
  /// In en, this message translates to:
  /// **'No transactions in this category'**
  String get chartNoCategoryItems;

  /// No description provided for @ledgerExpandMoreTransactions.
  ///
  /// In en, this message translates to:
  /// **'Show {count} more transactions'**
  String ledgerExpandMoreTransactions(int count);

  /// No description provided for @ledgerCollapseTransactions.
  ///
  /// In en, this message translates to:
  /// **'Collapse transactions'**
  String get ledgerCollapseTransactions;

  /// No description provided for @ledgerCatTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get ledgerCatTransfer;

  /// No description provided for @ledgerCatDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily Goods'**
  String get ledgerCatDaily;

  /// No description provided for @ledgerCatService.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get ledgerCatService;

  /// No description provided for @ledgerCatConsumption.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get ledgerCatConsumption;

  /// No description provided for @ledgerCatRedPacket.
  ///
  /// In en, this message translates to:
  /// **'Red Packet'**
  String get ledgerCatRedPacket;

  /// No description provided for @ledgerCatInvestExpense.
  ///
  /// In en, this message translates to:
  /// **'Investment'**
  String get ledgerCatInvestExpense;

  /// No description provided for @ledgerCatRepayment.
  ///
  /// In en, this message translates to:
  /// **'Repayment'**
  String get ledgerCatRepayment;

  /// No description provided for @ledgerCatBeauty.
  ///
  /// In en, this message translates to:
  /// **'Beauty'**
  String get ledgerCatBeauty;

  /// No description provided for @ledgerCatParenting.
  ///
  /// In en, this message translates to:
  /// **'Parenting'**
  String get ledgerCatParenting;

  /// No description provided for @ledgerCatPets.
  ///
  /// In en, this message translates to:
  /// **'Pets'**
  String get ledgerCatPets;

  /// No description provided for @freeRecordAccountLabel.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get freeRecordAccountLabel;

  /// No description provided for @freeRecordVoiceAction.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get freeRecordVoiceAction;

  /// No description provided for @freeRecordVoiceListening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get freeRecordVoiceListening;

  /// No description provided for @freeRecordVoiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'System voice input is unavailable on this device'**
  String get freeRecordVoiceUnavailable;

  /// No description provided for @freeRecordAutoClassifyPreview.
  ///
  /// In en, this message translates to:
  /// **'Auto: {category}'**
  String freeRecordAutoClassifyPreview(String category);

  /// No description provided for @freeRecordNoteFallback.
  ///
  /// In en, this message translates to:
  /// **'Note: {note}'**
  String freeRecordNoteFallback(String note);

  /// No description provided for @calcAddSubCategory.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get calcAddSubCategory;

  /// No description provided for @calcAddSubCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Sub-category'**
  String get calcAddSubCategoryTitle;

  /// No description provided for @calcAddSubCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'Sub-category name'**
  String get calcAddSubCategoryHint;

  /// No description provided for @calcNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Add a note'**
  String get calcNoteHint;

  /// No description provided for @calcSaveAndNext.
  ///
  /// In en, this message translates to:
  /// **'Save & Next'**
  String get calcSaveAndNext;

  /// No description provided for @calcSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get calcSave;

  /// No description provided for @calcSelectSubCategory.
  ///
  /// In en, this message translates to:
  /// **'Sub-category'**
  String get calcSelectSubCategory;

  /// No description provided for @navCenterAddCalculator.
  ///
  /// In en, this message translates to:
  /// **'Quick Calculator'**
  String get navCenterAddCalculator;

  /// No description provided for @settlementFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get settlementFilterAll;

  /// No description provided for @settlementFilterReimburse.
  ///
  /// In en, this message translates to:
  /// **'Reimburse'**
  String get settlementFilterReimburse;

  /// No description provided for @settlementFilterLend.
  ///
  /// In en, this message translates to:
  /// **'Lent'**
  String get settlementFilterLend;

  /// No description provided for @settlementFilterBorrow.
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get settlementFilterBorrow;

  /// No description provided for @settlementFilterSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled / Archived'**
  String get settlementFilterSettled;

  /// No description provided for @settlementNewAction.
  ///
  /// In en, this message translates to:
  /// **'Add Balance'**
  String get settlementNewAction;

  /// No description provided for @settlementNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New Balance Entry'**
  String get settlementNewTitle;

  /// No description provided for @settlementEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Record'**
  String get settlementEditTitle;

  /// No description provided for @settlementKindReimburse.
  ///
  /// In en, this message translates to:
  /// **'Reimburse'**
  String get settlementKindReimburse;

  /// No description provided for @settlementKindLend.
  ///
  /// In en, this message translates to:
  /// **'Lent Out'**
  String get settlementKindLend;

  /// No description provided for @settlementKindBorrow.
  ///
  /// In en, this message translates to:
  /// **'Borrowed'**
  String get settlementKindBorrow;

  /// No description provided for @settlementTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Purpose'**
  String get settlementTitleLabel;

  /// No description provided for @settlementTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Business taxi, Lent to friend'**
  String get settlementTitleHint;

  /// No description provided for @settlementCounterpartyLabel.
  ///
  /// In en, this message translates to:
  /// **'Person or Company (optional)'**
  String get settlementCounterpartyLabel;

  /// No description provided for @settlementCounterpartyHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Alex, Finance'**
  String get settlementCounterpartyHint;

  /// No description provided for @settlementAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get settlementAmountLabel;

  /// No description provided for @settlementDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get settlementDateLabel;

  /// No description provided for @settlementNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get settlementNotesLabel;

  /// No description provided for @settlementMarkSettled.
  ///
  /// In en, this message translates to:
  /// **'Settle & Archive'**
  String get settlementMarkSettled;

  /// No description provided for @settlementMarkReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get settlementMarkReopen;

  /// No description provided for @settlementSettledToast.
  ///
  /// In en, this message translates to:
  /// **'Settled and archived'**
  String get settlementSettledToast;

  /// No description provided for @settlementSavedToast.
  ///
  /// In en, this message translates to:
  /// **'Saved: {title} {amount}'**
  String settlementSavedToast(String title, String amount);

  /// No description provided for @settlementEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No balance records yet'**
  String get settlementEmptyTitle;

  /// No description provided for @settlementEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Track advances, loans, and repayments separately from daily spending'**
  String get settlementEmptyBody;

  /// No description provided for @settlementPendingReimburse.
  ///
  /// In en, this message translates to:
  /// **'Pending Claims'**
  String get settlementPendingReimburse;

  /// No description provided for @settlementPendingLend.
  ///
  /// In en, this message translates to:
  /// **'Receivable'**
  String get settlementPendingLend;

  /// No description provided for @settlementPendingBorrow.
  ///
  /// In en, this message translates to:
  /// **'Payable'**
  String get settlementPendingBorrow;

  /// No description provided for @settlementInvoicePacksAction.
  ///
  /// In en, this message translates to:
  /// **'Invoice Packs'**
  String get settlementInvoicePacksAction;

  /// No description provided for @settlementSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Balances'**
  String get settlementSectionTitle;

  /// No description provided for @settlementSectionEmpty.
  ///
  /// In en, this message translates to:
  /// **'No pending claims or IOUs'**
  String get settlementSectionEmpty;

  /// No description provided for @settlementExcludedHint.
  ///
  /// In en, this message translates to:
  /// **'Excluded from daily budget'**
  String get settlementExcludedHint;

  /// No description provided for @quickCaptureSettlementTitle.
  ///
  /// In en, this message translates to:
  /// **'Log Balance Entry'**
  String get quickCaptureSettlementTitle;

  /// No description provided for @quickCaptureSettlementSub.
  ///
  /// In en, this message translates to:
  /// **'Track claims, loans & debts outside daily budget'**
  String get quickCaptureSettlementSub;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Catch every moment of life'**
  String get splashTagline;

  /// Title shown in the voice listening bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get voiceListeningSheetTitle;

  /// Example phrase hint shown in the voice listening sheet
  ///
  /// In en, this message translates to:
  /// **'Try: \"Coffee 18.5\" or \"Taxi 25\"'**
  String get voiceListeningSheetHint;

  /// Cancel button in the voice listening sheet
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get voiceListeningCancel;

  /// Done button to finish voice capture and submit recognized text
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get voiceListeningDone;

  /// Button to clear recognized speech and restart listening
  ///
  /// In en, this message translates to:
  /// **'Re-record'**
  String get voiceListeningRerecord;

  /// Status message shown while the offline speech model initializes
  ///
  /// In en, this message translates to:
  /// **'Preparing offline voice engine…'**
  String get voiceListeningLoadingModel;

  /// Label above the live recognized speech transcript
  ///
  /// In en, this message translates to:
  /// **'Recognized'**
  String get voiceListeningLiveCaption;

  /// Placeholder text shown before any speech is recognized
  ///
  /// In en, this message translates to:
  /// **'Start speaking…'**
  String get voiceListeningNoSpeechYet;

  /// Title of the voice input setup guide sheet or screen
  ///
  /// In en, this message translates to:
  /// **'Voice Input Guide'**
  String get voiceGuideTitle;

  /// Subtitle explaining voice input options
  ///
  /// In en, this message translates to:
  /// **'Enable mic & system speech, or use keyboard dictation'**
  String get voiceGuideSubtitle;

  /// Subtitle shown when built-in offline speech recognition engine is active
  ///
  /// In en, this message translates to:
  /// **'Built-in 100% offline speech recognition — allow mic permission to log by voice'**
  String get voiceGuideSubtitleOffline;

  /// Status chip when microphone and speech recognition are ready
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get voiceGuideStatusReady;

  /// Status chip when microphone permission is missing
  ///
  /// In en, this message translates to:
  /// **'Mic Needed'**
  String get voiceGuideStatusNeedPermission;

  /// Status chip when falling back to keyboard dictation
  ///
  /// In en, this message translates to:
  /// **'Keyboard Dictation'**
  String get voiceGuideStatusKeyboardFallback;

  /// Step 1 heading in the voice input setup guide
  ///
  /// In en, this message translates to:
  /// **'1. Allow Microphone Permission'**
  String get voiceGuideStep1Title;

  /// Step 1 instructions for granting microphone permission
  ///
  /// In en, this message translates to:
  /// **'Tap \"Open System Settings\" below and allow Microphone access for CoinPouch.'**
  String get voiceGuideStep1Body;

  /// Step 2 heading for enabling OEM system speech service
  ///
  /// In en, this message translates to:
  /// **'2. Enable System Speech Service'**
  String get voiceGuideStep2Title;

  /// Step 2 instructions for enabling system speech recognition
  ///
  /// In en, this message translates to:
  /// **'Enable system speech recognition under Phone Settings → Language & Input → Voice Input.'**
  String get voiceGuideStep2Body;

  /// Step 3 heading for using keyboard dictation as fallback
  ///
  /// In en, this message translates to:
  /// **'3. Tip: Keyboard Voice Key'**
  String get voiceGuideStep3Title;

  /// Step 3 instructions for keyboard voice input fallback
  ///
  /// In en, this message translates to:
  /// **'If your phone restricts direct speech services, tap the Quick Note box and press your keyboard\'s mic key for instant auto-categorization!'**
  String get voiceGuideStep3Body;

  /// Primary CTA to open system app settings
  ///
  /// In en, this message translates to:
  /// **'Open System Settings'**
  String get voiceGuideOpenSettingsAction;

  /// Secondary CTA to focus the quick note text field for keyboard dictation
  ///
  /// In en, this message translates to:
  /// **'Focus Input for Keyboard Mic'**
  String get voiceGuideUseKeyboardAction;

  /// Toast shown when microphone permission is denied
  ///
  /// In en, this message translates to:
  /// **'Microphone permission denied. Follow the guide to enable.'**
  String get voicePermissionDeniedToast;

  /// Toast shown when voice input automatically logs an entry
  ///
  /// In en, this message translates to:
  /// **'Voice logged: {merchant} {amount}'**
  String voiceAutoSavedToast(String merchant, String amount);

  /// Toast shown when recognized voice text has no parseable amount and is placed into the input field
  ///
  /// In en, this message translates to:
  /// **'Voice text filled — add an amount to save'**
  String get voiceFilledNeedsAmountToast;

  /// Settings section header for quick entry and voice options
  ///
  /// In en, this message translates to:
  /// **'Quick Entry & Voice'**
  String get settingsGroupQuickVoice;

  /// Settings section header for piggy bank and reimbursements/IOUs
  ///
  /// In en, this message translates to:
  /// **'Savings & IOU'**
  String get settingsGroupAssets;

  /// Settings tile title for selecting the default payment account
  ///
  /// In en, this message translates to:
  /// **'Default Payment Account'**
  String get settingsDefaultAccountTitle;

  /// Settings tile subtitle for default payment account
  ///
  /// In en, this message translates to:
  /// **'Default account preselected in Quick Note & Calculator'**
  String get settingsDefaultAccountSub;

  /// Settings tile title for opening the voice input setup guide
  ///
  /// In en, this message translates to:
  /// **'Voice Input Setup Guide'**
  String get settingsVoiceGuideTileTitle;

  /// Settings tile subtitle for voice input setup guide
  ///
  /// In en, this message translates to:
  /// **'Check mic permission & OEM voice setup steps'**
  String get settingsVoiceGuideTileSub;

  /// Settings tile title for managing reimbursements and IOUs
  ///
  /// In en, this message translates to:
  /// **'Balances & IOU'**
  String get settingsSettlementsTileTitle;

  /// Settings tile subtitle for managing reimbursements and IOUs
  ///
  /// In en, this message translates to:
  /// **'Track claims, loans & debts outside daily spending'**
  String get settingsSettlementsTileSub;

  /// Backup description listing all v5 schema data included in encrypted backup
  ///
  /// In en, this message translates to:
  /// **'Includes ledger, sub-categories, piggy bank, balances, subscriptions & receipts'**
  String get settingsBackupDescV5;

  /// Hero card label for net receivable balance across reimbursements, loans and borrowings
  ///
  /// In en, this message translates to:
  /// **'Net Receivable'**
  String get settlementHeroNetReceivable;

  /// Hero card metric label for total receivable amount (reimbursements + loans)
  ///
  /// In en, this message translates to:
  /// **'Total Receivable'**
  String get settlementHeroReceivableTotal;

  /// Quick action button label to log a reimbursable advance
  ///
  /// In en, this message translates to:
  /// **'Reimburse'**
  String get settlementQuickReimburse;

  /// Quick action button label to log money lent out
  ///
  /// In en, this message translates to:
  /// **'Lend'**
  String get settlementQuickLend;

  /// Quick action button label to log money owed / borrowed
  ///
  /// In en, this message translates to:
  /// **'Borrow'**
  String get settlementQuickBorrow;

  /// Quick capture action label on the claims / settlements hub
  ///
  /// In en, this message translates to:
  /// **'Quick Add'**
  String get claimsQuickCaptureAction;

  /// Compact item count badge shown on settlement summary cards
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String settlementCardCount(int count);

  /// Action label to record a repayment made for a borrowed item
  ///
  /// In en, this message translates to:
  /// **'Record Repayment'**
  String get settlementRecordRepayment;

  /// Action label to record a collection received for a loan or reimbursement
  ///
  /// In en, this message translates to:
  /// **'Record Receipt'**
  String get settlementRecordCollection;

  /// Button label to open the partial payment / settlement sheet
  ///
  /// In en, this message translates to:
  /// **'Partial Pay'**
  String get settlementPartialAction;

  /// Status badge for items that have been partially settled
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get settlementPartiallySettledBadge;

  /// Progress label summarizing settled, total, and remaining amounts
  ///
  /// In en, this message translates to:
  /// **'Paid {settled} of {total} · {remaining} left'**
  String settlementSettledProgressLabel(String settled, String total, String remaining);

  /// Label for the amount already paid or collected
  ///
  /// In en, this message translates to:
  /// **'Settled Amount'**
  String get settlementPaidAmountLabel;

  /// Label for the remaining unsettled balance
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get settlementRemainingLabel;

  /// Field label for the amount of the current partial payment
  ///
  /// In en, this message translates to:
  /// **'This Payment'**
  String get settlementThisPaymentLabel;

  /// Tab title for logging a partial repayment or collection
  ///
  /// In en, this message translates to:
  /// **'Add Payment'**
  String get settlementTabPartialRecord;

  /// Tab title for directly editing total and settled amounts
  ///
  /// In en, this message translates to:
  /// **'Adjust Amounts'**
  String get settlementTabAdjustAmount;

  /// Live preview text showing remaining balance after applying the entered payment
  ///
  /// In en, this message translates to:
  /// **'Remaining after: {amount}'**
  String settlementPreviewRemaining(String amount);

  /// Live preview badge indicating the entered amount will fully settle the item
  ///
  /// In en, this message translates to:
  /// **'Will auto-settle'**
  String get settlementPreviewAutoSettle;

  /// Field label for adjusting the total settlement amount
  ///
  /// In en, this message translates to:
  /// **'Total Amount'**
  String get settlementAdjustTotalLabel;

  /// Field label for adjusting the settled amount directly
  ///
  /// In en, this message translates to:
  /// **'Paid/Received Amount'**
  String get settlementAdjustSettledLabel;

  /// Section title listing individual partial repayment or collection records
  ///
  /// In en, this message translates to:
  /// **'Payment History'**
  String get settlementPaymentsHistoryTitle;

  /// Empty state copy shown when an item has no partial payment history
  ///
  /// In en, this message translates to:
  /// **'No payments yet. Log partial amounts anytime.'**
  String get settlementPaymentsEmpty;

  /// Validation error when a partial payment exceeds the remaining balance
  ///
  /// In en, this message translates to:
  /// **'Amount exceeds remaining balance'**
  String get settlementErrorExceedsRemaining;

  /// Validation error when adjusted settled amount exceeds the total amount
  ///
  /// In en, this message translates to:
  /// **'Settled amount cannot exceed total'**
  String get settlementErrorSettledExceedsTotal;

  /// Toast confirmation after saving a partial payment or collection
  ///
  /// In en, this message translates to:
  /// **'Recorded {amount}'**
  String settlementPaymentSavedToast(String amount);

  /// Toast confirmation after removing a partial payment record
  ///
  /// In en, this message translates to:
  /// **'Payment removed'**
  String get settlementPaymentDeletedToast;

  /// Toast confirmation after updating total or settled amounts directly
  ///
  /// In en, this message translates to:
  /// **'Amounts updated'**
  String get settlementAdjustedToast;

  /// Quick-fill chip for paying the entire remaining balance
  ///
  /// In en, this message translates to:
  /// **'Full Balance'**
  String get settlementQuickPayAll;

  /// Quick-fill chip for paying 50% of the remaining balance
  ///
  /// In en, this message translates to:
  /// **'50%'**
  String get settlementQuickPayHalf;

  /// Quick-fill chip for paying 25% of the remaining balance
  ///
  /// In en, this message translates to:
  /// **'25%'**
  String get settlementQuickPayQuarter;

  /// Short button label to mark a settlement item as settled
  ///
  /// In en, this message translates to:
  /// **'Settle'**
  String get settlementSettleActionShort;

  /// App lock persistent lockout message when remaining cooldown is under one minute
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds}s.'**
  String appLockLockedOutSeconds(int seconds);

  /// App lock persistent lockout message when remaining cooldown is one minute or longer
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {minutes} min.'**
  String appLockLockedOutMinutes(int minutes);

  /// Badge label indicating a system permission is currently granted
  ///
  /// In en, this message translates to:
  /// **'Granted'**
  String get permissionStatusGranted;

  /// Badge label indicating a system permission is not granted
  ///
  /// In en, this message translates to:
  /// **'Not Granted'**
  String get permissionStatusDenied;

  /// Label for OS notifications permission row
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get permissionItemNotifications;

  /// Label for OS exact alarm scheduling permission row
  ///
  /// In en, this message translates to:
  /// **'Exact Alarms'**
  String get permissionItemExactAlarm;

  /// Label for OS microphone permission row used for voice bookkeeping
  ///
  /// In en, this message translates to:
  /// **'Microphone (Voice)'**
  String get permissionItemMicrophone;

  /// Label for OS camera permission row used for receipt capture
  ///
  /// In en, this message translates to:
  /// **'Camera (Receipts)'**
  String get permissionItemCamera;

  /// Action button to request a system permission
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get permissionActionAuthorize;

  /// Action button to open OS app settings
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get permissionActionOpenSettings;

  /// Title of the system permissions status card in Settings
  ///
  /// In en, this message translates to:
  /// **'System Permissions'**
  String get permissionStatusCardTitle;

  /// Subtitle explaining live refresh behavior of the system permissions card
  ///
  /// In en, this message translates to:
  /// **'Refreshes immediately on grant and automatically on return from system settings'**
  String get permissionStatusCardSub;

  /// Settings tile title for exporting unencrypted UTF-8 CSV files
  ///
  /// In en, this message translates to:
  /// **'Export Plaintext Data (CSV)'**
  String get settingsPlaintextExportLabel;

  /// Settings tile subtitle describing the 6 plaintext CSV files exported
  ///
  /// In en, this message translates to:
  /// **'Generate 6 UTF-8 BOM CSV files (transactions, accounts, categories, balances, subscriptions, piggy bank)'**
  String get settingsPlaintextExportSub;

  /// Confirmation dialog title warning that CSV export is unencrypted
  ///
  /// In en, this message translates to:
  /// **'Confirm Plaintext Export'**
  String get plaintextExportWarningTitle;

  /// Confirmation dialog body warning about unencrypted plaintext CSV files
  ///
  /// In en, this message translates to:
  /// **'Plaintext files are not encrypted — anyone who obtains them can read your data. Keep them safe and confirm to continue.'**
  String get plaintextExportWarningBody;

  /// Primary confirm button label for plaintext CSV export dialog
  ///
  /// In en, this message translates to:
  /// **'I Understand, Export'**
  String get plaintextExportConfirmAction;

  /// Toast message shown after exporting plaintext CSV files
  ///
  /// In en, this message translates to:
  /// **'Exported {count} CSV files ({size})'**
  String plaintextExportSuccess(int count, String size);

  /// Backup reminder banner title when the user has never exported an encrypted backup
  ///
  /// In en, this message translates to:
  /// **'No encrypted backup yet'**
  String get backupReminderBannerNeverTitle;

  /// Backup reminder banner title when the last encrypted backup is 30 or more days old
  ///
  /// In en, this message translates to:
  /// **'{days} days since last encrypted backup'**
  String backupReminderBannerOverdueTitle(int days);

  /// Backup reminder banner explanation text
  ///
  /// In en, this message translates to:
  /// **'CoinPouch stores data locally only. Export an encrypted backup periodically to prevent data loss.'**
  String get backupReminderBannerBody;

  /// Primary action button on the encrypted backup reminder banner
  ///
  /// In en, this message translates to:
  /// **'Back Up Now'**
  String get backupReminderActionNow;

  /// Compact badge label indicating an encrypted backup is due
  ///
  /// In en, this message translates to:
  /// **'Backup due'**
  String get backupReminderBadgeDue;

  /// Toast shown after snoozing the encrypted backup reminder for 7 days
  ///
  /// In en, this message translates to:
  /// **'Reminder snoozed for 7 days'**
  String get backupReminderDismissedToast;

  /// Settings toggle title for enabling or disabling real-time liquid glass effect
  ///
  /// In en, this message translates to:
  /// **'Liquid Glass Effect'**
  String get settingsGlassEffectTitle;

  /// Settings toggle subtitle when liquid glass effect is enabled
  ///
  /// In en, this message translates to:
  /// **'Real-time refractive glass on top bar, nav dock & key home cards'**
  String get settingsGlassEffectSubOn;

  /// Settings toggle subtitle when liquid glass effect is manually disabled
  ///
  /// In en, this message translates to:
  /// **'Using lightweight frosted fallback for higher frame rates'**
  String get settingsGlassEffectSubOff;

  /// Settings toggle subtitle when liquid glass effect was automatically disabled due to sustained low FPS
  ///
  /// In en, this message translates to:
  /// **'Auto-switched to frosted fallback after sustained <50fps (saved)'**
  String get settingsGlassEffectAutoDegraded;

  /// Settings toggle title for lightweight spring checkmark feedback after saving an entry
  ///
  /// In en, this message translates to:
  /// **'Entry Saved Feedback'**
  String get settingsBookingFeedbackTitle;

  /// Settings toggle subtitle explaining entry saved spring checkmark feedback
  ///
  /// In en, this message translates to:
  /// **'Show subtle spring checkmark feedback after saving an entry'**
  String get settingsBookingFeedbackSub;

  /// Summary label for total amount others owe the user (reimbursements + loans)
  ///
  /// In en, this message translates to:
  /// **'Owed to Me'**
  String get balancesOwedToMe;

  /// Short subtitle under Owed to Me hero tile
  ///
  /// In en, this message translates to:
  /// **'Receivable'**
  String get balancesOwedToMeSub;

  /// Summary label for total amount the user owes others
  ///
  /// In en, this message translates to:
  /// **'I Owe'**
  String get balancesIOwe;

  /// Short subtitle under I Owe hero tile
  ///
  /// In en, this message translates to:
  /// **'Payable'**
  String get balancesIOweSub;

  /// Summary label for net balance across owed to me minus I owe
  ///
  /// In en, this message translates to:
  /// **'Net Balance (Owed to Me − I Owe)'**
  String get balancesNetPosition;

  /// Hero chip badge showing number of overdue or due-soon open balance items
  ///
  /// In en, this message translates to:
  /// **'{count} due soon'**
  String settlementDueUrgentChip(int count);

  /// Form field label for optional settlement due date
  ///
  /// In en, this message translates to:
  /// **'Due Date (Optional)'**
  String get settlementDueDateLabel;

  /// Button label to clear the optional settlement due date
  ///
  /// In en, this message translates to:
  /// **'Clear due date'**
  String get settlementDueDateClear;

  /// Badge showing how many days past the due date a settlement is
  ///
  /// In en, this message translates to:
  /// **'Overdue by {days}d'**
  String settlementDueOverdue(int days);

  /// Badge showing that a settlement is due today
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get settlementDueToday;

  /// Badge showing how many days remain until a settlement due date
  ///
  /// In en, this message translates to:
  /// **'Due in {days}d'**
  String settlementDueInDays(int days);

  /// Action label to mark a settlement as settled and archive it
  ///
  /// In en, this message translates to:
  /// **'Settle & Archive'**
  String get settlementSettleArchiveAction;

  /// Action label to open the local reminder text generator sheet
  ///
  /// In en, this message translates to:
  /// **'Reminder Text'**
  String get settlementGenerateReminderAction;

  /// Title of the local settlement reminder text generator bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Generate Reminder Text'**
  String get settlementReminderSheetTitle;

  /// Subtitle explaining that reminder text is generated 100% locally offline
  ///
  /// In en, this message translates to:
  /// **'Generated locally only — copy to send manually, never sent over network'**
  String get settlementReminderSheetSub;

  /// Tone chip for polite/gentle settlement reminder text
  ///
  /// In en, this message translates to:
  /// **'Polite'**
  String get settlementReminderToneGentle;

  /// Tone chip for direct settlement reminder text
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get settlementReminderToneDirect;

  /// Tone chip for reimbursement claim follow-up text
  ///
  /// In en, this message translates to:
  /// **'Claim Follow-up'**
  String get settlementReminderToneReimburse;

  /// Button label to copy the generated reminder text to clipboard
  ///
  /// In en, this message translates to:
  /// **'Copy Text'**
  String get settlementReminderCopyAction;

  /// Toast shown after copying reminder text to clipboard
  ///
  /// In en, this message translates to:
  /// **'Reminder text copied'**
  String get settlementReminderCopiedToast;

  /// Card title for the monthly goals progress overview
  ///
  /// In en, this message translates to:
  /// **'Monthly Goals'**
  String get monthlyGoalsCardTitle;

  /// Hint explaining monthly goal settlement and zero-penalty reset
  ///
  /// In en, this message translates to:
  /// **'Settles month-end · Resets next month · Zero penalty'**
  String get monthlyGoalsResetHint;

  /// Action label to customize monthly goals
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get monthlyGoalsCustomizeAction;

  /// Remaining days needed to complete a day-based monthly goal
  ///
  /// In en, this message translates to:
  /// **'{count}d left'**
  String monthlyGoalsRemainingDays(int count);

  /// Remaining times needed to complete a count-based monthly goal
  ///
  /// In en, this message translates to:
  /// **'{count} left'**
  String monthlyGoalsRemainingTimes(int count);

  /// Badge shown when a monthly goal is completed
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get monthlyGoalsCompletedBadge;

  /// Toast shown when the user achieves a monthly goal
  ///
  /// In en, this message translates to:
  /// **'Awesome! Monthly goal achieved'**
  String get monthlyGoalsCelebrationToast;

  /// Monthly goal title for logging ledger entries on target days
  ///
  /// In en, this message translates to:
  /// **'Log expenses on {target} days'**
  String monthlyGoalLedgerDaysTitle(int target);

  /// Monthly goal title for consecutive under-budget days
  ///
  /// In en, this message translates to:
  /// **'{target}-day under-budget streak'**
  String monthlyGoalBudgetStreakTitle(int target);

  /// Monthly goal title for completing encrypted backups in the month
  ///
  /// In en, this message translates to:
  /// **'Complete {target} encrypted backup'**
  String monthlyGoalBackupTitle(int target);

  /// Monthly goal title for making piggy bank deposits in the month
  ///
  /// In en, this message translates to:
  /// **'Make {target} piggy bank deposits'**
  String monthlyGoalPiggyDepositsTitle(int target);

  /// Button label to reset monthly goals back to default definitions
  ///
  /// In en, this message translates to:
  /// **'Reset Defaults'**
  String get monthlyGoalsResetDefaults;

  /// Banner title shown on iOS when the bundled offline speech engine is unavailable
  ///
  /// In en, this message translates to:
  /// **'Offline Voice Engine Not Available on iOS'**
  String get iosVoiceFallbackTitle;

  /// Banner body explaining keyboard dictation fallback on iOS
  ///
  /// In en, this message translates to:
  /// **'The bundled sherpa-onnx offline speech engine is currently Android-only. Tap the input box to use iOS built-in keyboard dictation instead.'**
  String get iosVoiceFallbackBody;

  /// Info banner title inside Settings explaining iOS capability matrix
  ///
  /// In en, this message translates to:
  /// **'iOS Self-Test Capabilities'**
  String get iosPlatformNoticeTitle;

  /// Info banner body inside Settings explaining supported features and Android-only fallbacks on iOS
  ///
  /// In en, this message translates to:
  /// **'Local SQLCipher encryption, Face ID, local reminders, and in-app file import/export are supported. Bundled offline voice and external Share Extension are Android-only and gracefully fall back to keyboard dictation and Files import.'**
  String get iosPlatformNoticeBody;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
