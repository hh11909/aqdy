import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:equatable/equatable.dart';

/// Composer-level validation messages, shown above the input bar.
enum ComposerIssue {
  contractRequired,
  analysisContractRequired,
  unsupportedAttachment,
  tooManyAttachments,
  tooLargeAttachment,
  messageTooLong,
}

const _unset = Object();

/// State of the chat screen.
sealed class ChatState extends Equatable {
  const ChatState({
    this.chatId,
    this.title,
    this.messages = const [],
    this.pendingAttachments = const [],
    this.failedSendText,
    this.isLoadingChat = false,
    this.isBusy = false,
    this.isExportingPdf = false,
    this.composerIssue,
    this.errorCode,
    this.quotaResetAt,
  });

  /// The open chat, or null before the first message succeeds.
  final String? chatId;

  /// Contract title of a reopened chat; null for a new chat.
  final String? title;

  final List<ChatMessage> messages;

  /// Files picked for the next message, not sent yet.
  final List<ChatAttachment> pendingAttachments;

  /// The text of the last failed send, to put back in the composer.
  final String? failedSendText;

  /// True while a saved chat is being loaded for reopening.
  final bool isLoadingChat;

  /// True while a send request or its event stream runs.
  final bool isBusy;

  /// True while an analysis PDF is downloading or the save dialog is open.
  final bool isExportingPdf;

  /// Validation message above the input bar, if any.
  final ComposerIssue? composerIssue;

  /// Error of the last open, send, job or export, shown as a card.
  final ChatErrorCode? errorCode;

  /// When the Gemini quota resets, for a [ChatErrorCode.quotaExhausted] error.
  final DateTime? quotaResetAt;

  /// True when the conversation has a finished analysis, so the server accepts
  /// follow-up questions for it.
  bool get hasAnalysis => messages.any(
    (message) => message is AnalysisMessage && message.isComplete,
  );

  /// True when the next message must carry a contract file: a new chat, or a
  /// chat whose analysis did not finish.
  bool get needsContract =>
      pendingAttachments.isEmpty && (chatId == null || !hasAnalysis);

  /// Setting [errorCode] without [quotaResetAt] clears the reset time.
  ChatConversationState copyWith({
    String? chatId,
    String? title,
    List<ChatMessage>? messages,
    List<ChatAttachment>? pendingAttachments,
    Object? failedSendText = _unset,
    bool? isLoadingChat,
    bool? isBusy,
    bool? isExportingPdf,
    Object? composerIssue = _unset,
    Object? errorCode = _unset,
    Object? quotaResetAt = _unset,
  }) {
    return ChatConversationState(
      chatId: chatId ?? this.chatId,
      title: title ?? this.title,
      messages: messages ?? this.messages,
      pendingAttachments: pendingAttachments ?? this.pendingAttachments,
      failedSendText: identical(failedSendText, _unset)
          ? this.failedSendText
          : failedSendText as String?,
      isLoadingChat: isLoadingChat ?? this.isLoadingChat,
      isBusy: isBusy ?? this.isBusy,
      isExportingPdf: isExportingPdf ?? this.isExportingPdf,
      composerIssue: identical(composerIssue, _unset)
          ? this.composerIssue
          : composerIssue as ComposerIssue?,
      errorCode: identical(errorCode, _unset)
          ? this.errorCode
          : errorCode as ChatErrorCode?,
      quotaResetAt: identical(quotaResetAt, _unset)
          ? (identical(errorCode, _unset) ? this.quotaResetAt : null)
          : quotaResetAt as DateTime?,
    );
  }

  @override
  List<Object?> get props => [
    chatId,
    title,
    messages,
    pendingAttachments,
    failedSendText,
    isLoadingChat,
    isBusy,
    isExportingPdf,
    composerIssue,
    errorCode,
    quotaResetAt,
  ];
}

/// The conversation as currently known: optimistic user messages, streaming
/// answers, pending files and the last error.
final class ChatConversationState extends ChatState {
  const ChatConversationState({
    super.chatId,
    super.title,
    super.messages,
    super.pendingAttachments,
    super.failedSendText,
    super.isLoadingChat,
    super.isBusy,
    super.isExportingPdf,
    super.composerIssue,
    super.errorCode,
    super.quotaResetAt,
  });
}
