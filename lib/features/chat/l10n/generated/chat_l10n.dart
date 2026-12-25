import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'chat_l10n_ar.dart';
import 'chat_l10n_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ChatL10n
/// returned by `ChatL10n.of(context)`.
///
/// Applications need to include `ChatL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/chat_l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ChatL10n.localizationsDelegates,
///   supportedLocales: ChatL10n.supportedLocales,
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
/// be consistent with the languages listed in the ChatL10n.supportedLocales
/// property.
abstract class ChatL10n {
  ChatL10n(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ChatL10n of(BuildContext context) {
    return Localizations.of<ChatL10n>(context, ChatL10n)!;
  }

  static const LocalizationsDelegate<ChatL10n> delegate = _ChatL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// Big gradient greeting shown while the chat has no messages.
  ///
  /// In en, this message translates to:
  /// **'Hello.'**
  String get emptyGreeting;

  /// One-line subtitle under the empty-chat greeting.
  ///
  /// In en, this message translates to:
  /// **'Let\'s safeguard your contracts against asymmetric liability and unfair clauses.'**
  String get emptySubtitle;

  /// Empty-chat suggestion chip; tapping puts this text in the composer.
  ///
  /// In en, this message translates to:
  /// **'Check for hidden exploitation'**
  String get suggestionHiddenClauses;

  /// Second empty-chat suggestion chip; tapping puts this text in the composer.
  ///
  /// In en, this message translates to:
  /// **'Audit lease agreement'**
  String get suggestionAuditLease;

  /// Placeholder inside the chat input bar.
  ///
  /// In en, this message translates to:
  /// **'Ask Aqdy about the terms'**
  String get inputHint;

  /// Sender label above the user's message bubble.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get youLabel;

  /// Sender label above an answer from Aqdy.
  ///
  /// In en, this message translates to:
  /// **'Aqdy'**
  String get assistantName;

  /// Risk level label: safe.
  ///
  /// In en, this message translates to:
  /// **'Safe'**
  String get riskSafe;

  /// Risk level label: caution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get riskCaution;

  /// Risk level label: danger.
  ///
  /// In en, this message translates to:
  /// **'Danger'**
  String get riskDanger;

  /// Label of the risk-level stat tile on the analysis card.
  ///
  /// In en, this message translates to:
  /// **'Risk level'**
  String get riskLevelTile;

  /// Label of the party-balance stat tile on the analysis card.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balanceTile;

  /// Shown as the Balance tile value when party_balance.favors is balanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get balanceBalanced;

  /// Heading over the analysis summary paragraph.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summaryTitle;

  /// Heading over the list of parties in the analysis card.
  ///
  /// In en, this message translates to:
  /// **'Parties'**
  String get partiesTitle;

  /// Heading over the flagged clause cards.
  ///
  /// In en, this message translates to:
  /// **'Flagged clauses'**
  String get flaggedClausesTitle;

  /// Count pill beside the Flagged clauses heading.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No flags} =1{1 flag} other{{count} flags}}'**
  String flaggedCount(int count);

  /// Heading over the key dates list in the analysis card.
  ///
  /// In en, this message translates to:
  /// **'Key dates'**
  String get keyDatesTitle;

  /// Label over the quoted snippet of a flagged clause (the red box).
  ///
  /// In en, this message translates to:
  /// **'Current text'**
  String get clauseCurrentText;

  /// Label over the suggested rewrite of a flagged clause (the blue box).
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get clauseSuggested;

  /// Button on a clause card that copies the suggested wording.
  ///
  /// In en, this message translates to:
  /// **'Copy suggestion'**
  String get copySuggestion;

  /// Confirmation shown after copying a clause suggestion.
  ///
  /// In en, this message translates to:
  /// **'Suggestion copied'**
  String get suggestionCopied;

  /// Clause severity label: low.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get severityLow;

  /// Clause severity label: medium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get severityMedium;

  /// Clause severity label: high.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get severityHigh;

  /// Clause category label: payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get categoryPayment;

  /// Clause category label: termination.
  ///
  /// In en, this message translates to:
  /// **'Termination'**
  String get categoryTermination;

  /// Clause category label: penalty.
  ///
  /// In en, this message translates to:
  /// **'Penalty'**
  String get categoryPenalty;

  /// Clause category label: liability.
  ///
  /// In en, this message translates to:
  /// **'Liability'**
  String get categoryLiability;

  /// Clause category label: renewal.
  ///
  /// In en, this message translates to:
  /// **'Renewal'**
  String get categoryRenewal;

  /// Clause category label: confidentiality.
  ///
  /// In en, this message translates to:
  /// **'Confidentiality'**
  String get categoryConfidentiality;

  /// Clause category label: non_compete.
  ///
  /// In en, this message translates to:
  /// **'Non-compete'**
  String get categoryNonCompete;

  /// Clause category label: jurisdiction.
  ///
  /// In en, this message translates to:
  /// **'Jurisdiction'**
  String get categoryJurisdiction;

  /// Clause category label: hidden_fee.
  ///
  /// In en, this message translates to:
  /// **'Hidden fee'**
  String get categoryHiddenFee;

  /// Clause category label: other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// Key date kind label: renewal.
  ///
  /// In en, this message translates to:
  /// **'Renewal'**
  String get keyDateRenewal;

  /// Key date kind label: notice.
  ///
  /// In en, this message translates to:
  /// **'Notice'**
  String get keyDateNotice;

  /// Key date kind label: payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get keyDatePayment;

  /// Key date kind label: end.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get keyDateEnd;

  /// One-line disclaimer under the analysis card.
  ///
  /// In en, this message translates to:
  /// **'Aqdy reviews contracts for risks and is not a substitute for licensed legal advice.'**
  String get disclaimer;

  /// Title of the inline error card shown when a request or job fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t finish'**
  String get errorTitle;

  /// Error card text for code validation_failed.
  ///
  /// In en, this message translates to:
  /// **'Check the message and files, then try again'**
  String get errorValidation;

  /// Error card text for code unauthorized.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again'**
  String get errorUnauthorized;

  /// Error card text for code plan_limit_reached.
  ///
  /// In en, this message translates to:
  /// **'You reached your plan\'s monthly limit'**
  String get errorPlanLimit;

  /// Error card text for code not_found.
  ///
  /// In en, this message translates to:
  /// **'This chat no longer exists'**
  String get errorNotFound;

  /// Error card text for code file_too_large.
  ///
  /// In en, this message translates to:
  /// **'The files are too large for one message'**
  String get errorFileTooLarge;

  /// Error card text for code invalid_file_type.
  ///
  /// In en, this message translates to:
  /// **'Only JPG, PNG, HEIC and PDF files are accepted'**
  String get errorInvalidFileType;

  /// Error card text for code rate_limited.
  ///
  /// In en, this message translates to:
  /// **'The AI is busy right now (Gemini free tier per-minute limit). Try again in a minute'**
  String get errorRateLimited;

  /// Error card text for code quota_exhausted when the reset time is unknown.
  ///
  /// In en, this message translates to:
  /// **'Aqdy\'s free AI limit for today (Gemini free tier) is used up. It resets in a few hours. Try again then'**
  String get errorQuotaExhausted;

  /// Error card text for code quota_exhausted; time is the local reset date and time, e.g. Dec 17, 10:00 AM.
  ///
  /// In en, this message translates to:
  /// **'Aqdy\'s free AI limit for today (Gemini free tier) is used up. It resets at {time}. Try again then'**
  String errorQuotaExhaustedAt(String time);

  /// Error card text for code internal.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again'**
  String get errorInternal;

  /// Error card text for code ai_failed.
  ///
  /// In en, this message translates to:
  /// **'Aqdy could not finish this review. Try again'**
  String get errorAiFailed;

  /// Error card text when the device is offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again'**
  String get errorNetwork;

  /// Error card text for codes 502/503 when the backend is waking up.
  ///
  /// In en, this message translates to:
  /// **'The server is starting up. Try again in a moment'**
  String get errorServiceUnavailable;

  /// Generic error card text.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again'**
  String get errorUnknown;

  /// Error card button that retries the failed request or job.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionTryAgain;

  /// Error card button for plan_limit_reached that opens the subscription screen.
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get actionUpgrade;

  /// Validation message when a picked attachment is not an allowed type.
  ///
  /// In en, this message translates to:
  /// **'Only JPG, PNG, HEIC and PDF files are accepted.'**
  String get attachmentUnsupported;

  /// Validation message when a message would hold more files than the limit.
  ///
  /// In en, this message translates to:
  /// **'You can attach up to {count} files.'**
  String attachmentTooMany(int count);

  /// Validation message when the picked files exceed the total size limit.
  ///
  /// In en, this message translates to:
  /// **'Attachments can total up to {size} MB.'**
  String attachmentTooLarge(int size);

  /// Message shown when the user tries to start a new chat with text only.
  ///
  /// In en, this message translates to:
  /// **'Attach a contract (PDF or photo) to start'**
  String get contractRequired;

  /// Message shown when the user tries to send text only in a chat whose analysis did not finish.
  ///
  /// In en, this message translates to:
  /// **'The review didn\'t finish. Attach the contract again to start a new review.'**
  String get analysisContractRequired;

  /// Tooltip of the remove button on a pending attachment chip.
  ///
  /// In en, this message translates to:
  /// **'Remove file'**
  String get removeAttachmentTooltip;

  /// Attachment size under one megabyte, in kilobytes.
  ///
  /// In en, this message translates to:
  /// **'{size} KB'**
  String fileSizeKb(String size);

  /// Attachment size in megabytes.
  ///
  /// In en, this message translates to:
  /// **'{size} MB'**
  String fileSizeMb(String size);

  /// Heading of the bottom sheet that asks where to attach a file from.
  ///
  /// In en, this message translates to:
  /// **'Add a file'**
  String get attachMenuTitle;

  /// Attach menu option: open the device camera and use the photo.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get attachFromCamera;

  /// Attach menu option: open the phone's file browser.
  ///
  /// In en, this message translates to:
  /// **'Choose from device'**
  String get attachFromDevice;

  /// Attach menu option: pick a file from Google Drive in the system document picker.
  ///
  /// In en, this message translates to:
  /// **'Google Drive'**
  String get attachFromDrive;

  /// Button that closes the attach source menu without picking a source.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get attachMenuCancel;

  /// Button on a finished analysis card that downloads and saves the report as a flattened PDF.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get exportPdf;

  /// Snackbar shown after the analysis PDF was saved to the device.
  ///
  /// In en, this message translates to:
  /// **'PDF saved'**
  String get exportPdfSaved;

  /// File count card on a user message reopened from history, where only the number of attached files is kept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String filesCount(int count);

  /// Snackbar shown when opening the camera or file picker fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the camera or file picker. Check permissions and try again'**
  String get attachmentPickerFailed;

  /// Snackbar shown after a camera photo is attached, with an action to take another page.
  ///
  /// In en, this message translates to:
  /// **'Photo attached'**
  String get cameraPhotoAttached;

  /// Snackbar action that reopens the camera to attach one more page.
  ///
  /// In en, this message translates to:
  /// **'Take another page'**
  String get takeAnotherPage;

  /// Hint shown in the analysis skeleton while the AI is still working.
  ///
  /// In en, this message translates to:
  /// **'This can take a few minutes'**
  String get analysisWaitHint;

  /// Character counter shown above the composer while typing; count is what the user typed and max is the 4,000-character message limit.
  ///
  /// In en, this message translates to:
  /// **'{count} / {max}'**
  String messageCharacterCount(int count, int max);

  /// Validation message when the typed message exceeds the 4,000-character limit.
  ///
  /// In en, this message translates to:
  /// **'Messages can be up to 4,000 characters.'**
  String get messageTooLong;
}

class _ChatL10nDelegate extends LocalizationsDelegate<ChatL10n> {
  const _ChatL10nDelegate();

  @override
  Future<ChatL10n> load(Locale locale) {
    return SynchronousFuture<ChatL10n>(lookupChatL10n(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_ChatL10nDelegate old) => false;
}

ChatL10n lookupChatL10n(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar': return ChatL10nAr();
    case 'en': return ChatL10nEn();
  }

  throw FlutterError(
    'ChatL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
