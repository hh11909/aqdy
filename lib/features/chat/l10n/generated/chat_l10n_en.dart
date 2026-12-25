// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'chat_l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class ChatL10nEn extends ChatL10n {
  ChatL10nEn([String locale = 'en']) : super(locale);

  @override
  String get emptyGreeting => 'Hello.';

  @override
  String get emptySubtitle => 'Let\'s safeguard your contracts against asymmetric liability and unfair clauses.';

  @override
  String get suggestionHiddenClauses => 'Check for hidden exploitation';

  @override
  String get suggestionAuditLease => 'Audit lease agreement';

  @override
  String get inputHint => 'Ask Aqdy about the terms';

  @override
  String get youLabel => 'You';

  @override
  String get assistantName => 'Aqdy';

  @override
  String get riskSafe => 'Safe';

  @override
  String get riskCaution => 'Caution';

  @override
  String get riskDanger => 'Danger';

  @override
  String get riskLevelTile => 'Risk level';

  @override
  String get balanceTile => 'Balance';

  @override
  String get balanceBalanced => 'Balanced';

  @override
  String get summaryTitle => 'Summary';

  @override
  String get partiesTitle => 'Parties';

  @override
  String get flaggedClausesTitle => 'Flagged clauses';

  @override
  String flaggedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count flags',
      one: '1 flag',
      zero: 'No flags',
    );
    return '$_temp0';
  }

  @override
  String get keyDatesTitle => 'Key dates';

  @override
  String get clauseCurrentText => 'Current text';

  @override
  String get clauseSuggested => 'Suggested';

  @override
  String get copySuggestion => 'Copy suggestion';

  @override
  String get suggestionCopied => 'Suggestion copied';

  @override
  String get severityLow => 'Low';

  @override
  String get severityMedium => 'Medium';

  @override
  String get severityHigh => 'High';

  @override
  String get categoryPayment => 'Payment';

  @override
  String get categoryTermination => 'Termination';

  @override
  String get categoryPenalty => 'Penalty';

  @override
  String get categoryLiability => 'Liability';

  @override
  String get categoryRenewal => 'Renewal';

  @override
  String get categoryConfidentiality => 'Confidentiality';

  @override
  String get categoryNonCompete => 'Non-compete';

  @override
  String get categoryJurisdiction => 'Jurisdiction';

  @override
  String get categoryHiddenFee => 'Hidden fee';

  @override
  String get categoryOther => 'Other';

  @override
  String get keyDateRenewal => 'Renewal';

  @override
  String get keyDateNotice => 'Notice';

  @override
  String get keyDatePayment => 'Payment';

  @override
  String get keyDateEnd => 'End';

  @override
  String get disclaimer => 'Aqdy reviews contracts for risks and is not a substitute for licensed legal advice.';

  @override
  String get errorTitle => 'Couldn\'t finish';

  @override
  String get errorValidation => 'Check the message and files, then try again';

  @override
  String get errorUnauthorized => 'Please sign in again';

  @override
  String get errorPlanLimit => 'You reached your plan\'s monthly limit';

  @override
  String get errorNotFound => 'This chat no longer exists';

  @override
  String get errorFileTooLarge => 'The files are too large for one message';

  @override
  String get errorInvalidFileType => 'Only JPG, PNG, HEIC and PDF files are accepted';

  @override
  String get errorRateLimited => 'The AI is busy right now (Gemini free tier per-minute limit). Try again in a minute';

  @override
  String get errorQuotaExhausted => 'Aqdy\'s free AI limit for today (Gemini free tier) is used up. It resets in a few hours. Try again then';

  @override
  String errorQuotaExhaustedAt(String time) {
    return 'Aqdy\'s free AI limit for today (Gemini free tier) is used up. It resets at $time. Try again then';
  }

  @override
  String get errorInternal => 'Something went wrong. Try again';

  @override
  String get errorAiFailed => 'Aqdy could not finish this review. Try again';

  @override
  String get errorNetwork => 'No connection. Check your internet and try again';

  @override
  String get errorServiceUnavailable => 'The server is starting up. Try again in a moment';

  @override
  String get errorUnknown => 'Something went wrong. Try again';

  @override
  String get actionTryAgain => 'Try again';

  @override
  String get actionUpgrade => 'Upgrade';

  @override
  String get attachmentUnsupported => 'Only JPG, PNG, HEIC and PDF files are accepted.';

  @override
  String attachmentTooMany(int count) {
    return 'You can attach up to $count files.';
  }

  @override
  String attachmentTooLarge(int size) {
    return 'Attachments can total up to $size MB.';
  }

  @override
  String get contractRequired => 'Attach a contract (PDF or photo) to start';

  @override
  String get analysisContractRequired => 'The review didn\'t finish. Attach the contract again to start a new review.';

  @override
  String get removeAttachmentTooltip => 'Remove file';

  @override
  String fileSizeKb(String size) {
    return '$size KB';
  }

  @override
  String fileSizeMb(String size) {
    return '$size MB';
  }

  @override
  String get attachMenuTitle => 'Add a file';

  @override
  String get attachFromCamera => 'Take a photo';

  @override
  String get attachFromDevice => 'Choose from device';

  @override
  String get attachFromDrive => 'Google Drive';

  @override
  String get attachMenuCancel => 'Cancel';

  @override
  String get exportPdf => 'Export PDF';

  @override
  String get exportPdfSaved => 'PDF saved';

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get attachmentPickerFailed => 'Couldn\'t open the camera or file picker. Check permissions and try again';

  @override
  String get cameraPhotoAttached => 'Photo attached';

  @override
  String get takeAnotherPage => 'Take another page';

  @override
  String get analysisWaitHint => 'This can take a few minutes';

  @override
  String messageCharacterCount(int count, int max) {
    return '$count / $max';
  }

  @override
  String get messageTooLong => 'Messages can be up to 4,000 characters.';
}
