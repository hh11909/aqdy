import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/l10n/generated/chat_l10n.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_state.dart';

/// Localized text for the chat's enums and validation messages.
extension ChatMessagesText on ChatL10n {
  String riskLevelLabel(RiskLevel level) => switch (level) {
    RiskLevel.safe => riskSafe,
    RiskLevel.caution => riskCaution,
    RiskLevel.danger => riskDanger,
  };

  String clauseSeverityLabel(ClauseSeverity severity) => switch (severity) {
    ClauseSeverity.low => severityLow,
    ClauseSeverity.medium => severityMedium,
    ClauseSeverity.high => severityHigh,
  };

  String clauseCategoryLabel(ClauseCategory category) => switch (category) {
    ClauseCategory.payment => categoryPayment,
    ClauseCategory.termination => categoryTermination,
    ClauseCategory.penalty => categoryPenalty,
    ClauseCategory.liability => categoryLiability,
    ClauseCategory.renewal => categoryRenewal,
    ClauseCategory.confidentiality => categoryConfidentiality,
    ClauseCategory.nonCompete => categoryNonCompete,
    ClauseCategory.jurisdiction => categoryJurisdiction,
    ClauseCategory.hiddenFee => categoryHiddenFee,
    ClauseCategory.other => categoryOther,
  };

  String keyDateKindLabel(KeyDateKind kind) => switch (kind) {
    KeyDateKind.renewal => keyDateRenewal,
    KeyDateKind.notice => keyDateNotice,
    KeyDateKind.payment => keyDatePayment,
    KeyDateKind.end => keyDateEnd,
  };

  String errorText(ChatErrorCode code) => switch (code) {
    ChatErrorCode.validationFailed => errorValidation,
    ChatErrorCode.unauthorized => errorUnauthorized,
    ChatErrorCode.planLimitReached => errorPlanLimit,
    ChatErrorCode.notFound => errorNotFound,
    ChatErrorCode.fileTooLarge => errorFileTooLarge,
    ChatErrorCode.invalidFileType => errorInvalidFileType,
    ChatErrorCode.rateLimited => errorRateLimited,
    ChatErrorCode.quotaExhausted => errorQuotaExhausted,
    ChatErrorCode.internal => errorInternal,
    ChatErrorCode.aiFailed => errorAiFailed,
    ChatErrorCode.network => errorNetwork,
    ChatErrorCode.serviceUnavailable => errorServiceUnavailable,
    ChatErrorCode.unknown => errorUnknown,
  };

  String composerIssueText(ComposerIssue issue) => switch (issue) {
    ComposerIssue.contractRequired => contractRequired,
    ComposerIssue.analysisContractRequired => analysisContractRequired,
    ComposerIssue.unsupportedAttachment => attachmentUnsupported,
    ComposerIssue.tooManyAttachments => attachmentTooMany(
      maxAttachmentsPerMessage,
    ),
    ComposerIssue.tooLargeAttachment => attachmentTooLarge(
      maxTotalAttachmentBytes ~/ (1024 * 1024),
    ),
    ComposerIssue.messageTooLong => messageTooLong,
  };

  String fileSize(int bytes) {
    const megabyte = 1024 * 1024;
    if (bytes >= megabyte) {
      return fileSizeMb((bytes / megabyte).toStringAsFixed(1));
    }
    final kb = (bytes / 1024).ceil();
    return fileSizeKb(kb.toString());
  }
}
