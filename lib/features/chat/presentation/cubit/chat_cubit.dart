import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_job.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/domain/message_rules.dart';
import 'package:aqdy/features/chat/domain/repositories/chat_repository.dart';
import 'package:aqdy/features/chat/domain/repositories/pdf_file_saver.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Owns one chat conversation: pending files, optimistic messages and the
/// streaming analysis/follow-up answer.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit(
    this._repository,
    this._pdfSaver, {
    DateTime Function()? now,
    Future<void> Function()? releaseTemporaryFiles,
  }) : _now = now ?? DateTime.now,
       _releaseFiles = releaseTemporaryFiles,
       super(const ChatConversationState());

  final ChatRepository _repository;
  final PdfFileSaver _pdfSaver;
  final DateTime Function() _now;
  final Future<void> Function()? _releaseFiles;
  int _localCounter = 0;

  String? _requestedChatId;
  String? _failedUserMessageId;
  String? _failedExportId;
  String? _submittedText;
  List<ChatAttachment> _submittedAttachments = const [];
  String? _submittedUserMessageId;
  bool _tempFilesPendingCleanup = false;

  String _nextLocalId() => 'local-${++_localCounter}';

  @override
  Future<void> close() async {
    final closing = super.close();
    await _releaseTempFiles();
    await closing;
  }

  /// Validates and queues files for the next message.
  void attach(List<ChatAttachment> files) {
    if (files.isEmpty) return;
    final rejection = validateAttachmentSelection(
      pending: state.pendingAttachments,
      selected: files,
    );
    if (rejection != null) {
      emit(
        state.copyWith(
          composerIssue: switch (rejection) {
            AttachmentRejection.unsupportedType =>
              ComposerIssue.unsupportedAttachment,
            AttachmentRejection.tooManyFiles =>
              ComposerIssue.tooManyAttachments,
            AttachmentRejection.totalTooLarge =>
              ComposerIssue.tooLargeAttachment,
          },
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        pendingAttachments: [...state.pendingAttachments, ...files],
        composerIssue: null,
      ),
    );
    _tempFilesPendingCleanup = true;
  }

  void removeAttachment(ChatAttachment attachment) {
    final next = [...state.pendingAttachments]..remove(attachment);
    emit(state.copyWith(pendingAttachments: next, composerIssue: null));
  }

  /// Loads a saved chat from the server, then follows its pending job stream
  /// when one is still running. Ignored while busy or already loading.
  Future<void> openChat(String chatId) async {
    if (state.isBusy || state.isLoadingChat) return;
    _requestedChatId = chatId;
    _failedUserMessageId = null;
    _failedExportId = null;
    _clearSubmitted();
    emit(state.copyWith(isLoadingChat: true, errorCode: null));

    final result = await _repository.fetchChat(chatId);
    if (isClosed) return;

    final ChatConversation conversation;
    switch (result) {
      case Success(:final value):
        conversation = value;
      case ResultFailure(:final failure):
        emit(
          state.copyWith(
            isLoadingChat: false,
            errorCode: chatErrorCodeOf(failure),
          ),
        );
        return;
    }

    emit(
      state.copyWith(
        chatId: conversation.chatId,
        title: conversation.title,
        messages: conversation.messages,
        isLoadingChat: false,
        errorCode: conversation.analysisFailed ? ChatErrorCode.aiFailed : null,
      ),
    );

    final pendingJobId = conversation.pendingJobId;
    if (pendingJobId == null) return;

    final assistantId = _nextLocalId();
    final ChatMessage assistant = switch (conversation.pendingJobKind ??
        ChatJobKind.followUp) {
      ChatJobKind.analysis => AnalysisMessage(
        id: assistantId,
        createdAt: _now(),
      ),
      ChatJobKind.followUp => FollowUpMessage(
        id: assistantId,
        createdAt: _now(),
      ),
    };
    emit(
      state.copyWith(messages: [...state.messages, assistant], isBusy: true),
    );
    await _followJob(assistantId: assistantId, jobId: pendingJobId);
  }

  /// Sends [text] with the pending files, then follows the job stream until
  /// `done` or `error`. Ignored while busy or when there is nothing to send.
  Future<void> send({required String text}) async {
    if (state.isBusy || state.isLoadingChat) return;
    final trimmed = text.trim();
    final attachments = List<ChatAttachment>.unmodifiable(
      state.pendingAttachments,
    );
    if (trimmed.isEmpty && attachments.isEmpty) return;

    if (text.length > maxMessageTextLength) {
      emit(state.copyWith(composerIssue: ComposerIssue.messageTooLong));
      return;
    }
    if (state.chatId == null && attachments.isEmpty) {
      emit(state.copyWith(composerIssue: ComposerIssue.contractRequired));
      return;
    }
    if (!state.hasAnalysis && attachments.isEmpty) {
      emit(
        state.copyWith(composerIssue: ComposerIssue.analysisContractRequired),
      );
      return;
    }

    final userMessage = UserMessage(
      id: _nextLocalId(),
      createdAt: _now(),
      text: trimmed.isEmpty ? null : trimmed,
      attachments: attachments,
    );
    _submittedText = trimmed.isEmpty ? null : trimmed;
    _submittedAttachments = attachments;
    _submittedUserMessageId = userMessage.id;
    _failedUserMessageId = null;
    _failedExportId = null;
    if (attachments.isNotEmpty) _tempFilesPendingCleanup = true;
    emit(
      state.copyWith(
        messages: [...state.messages, userMessage],
        pendingAttachments: const [],
        failedSendText: null,
        isBusy: true,
        composerIssue: null,
        errorCode: null,
      ),
    );

    final result = await _repository.sendMessage(
      chatId: state.chatId,
      text: trimmed.isEmpty ? null : trimmed,
      attachments: attachments,
    );
    if (isClosed) return;

    final ChatJob job;
    switch (result) {
      case Success(:final value):
        job = value;
      case ResultFailure(:final failure):
        // The text and files return to the composer, so drop the optimistic
        // bubble; resending must not show the same message twice.
        _clearSubmitted();
        emit(
          state.copyWith(
            messages: state.messages
                .where((message) => message.id != userMessage.id)
                .toList(growable: false),
            isBusy: false,
            errorCode: chatErrorCodeOf(failure),
            pendingAttachments: attachments,
            failedSendText: trimmed.isEmpty ? null : trimmed,
          ),
        );
        return;
    }

    _requestedChatId = job.chatId;

    final assistantId = job.messageId;
    final ChatMessage assistant = switch (job.kind) {
      ChatJobKind.analysis => AnalysisMessage(
        id: assistantId,
        createdAt: _now(),
      ),
      ChatJobKind.followUp => FollowUpMessage(
        id: assistantId,
        createdAt: _now(),
      ),
    };
    emit(
      state.copyWith(
        chatId: job.chatId,
        messages: [...state.messages, assistant],
      ),
    );

    await _followJob(assistantId: assistantId, jobId: job.jobId);
  }

  /// Streams job events into the placeholder message until `done` or `error`.
  Future<void> _followJob({
    required String assistantId,
    required String jobId,
  }) async {
    await for (final event in _repository.jobEvents(jobId)) {
      if (isClosed) return;
      switch (event) {
        case ChatRiskEvent(:final risk):
          if (risk.contractTitle.isNotEmpty &&
              risk.contractTitle != state.title) {
            emit(state.copyWith(title: risk.contractTitle));
          }
          // A reconnect replays the whole analysis from `risk`; start a fresh
          // draft so clauses, key dates and explanation are not duplicated.
          _updateAnalysis(assistantId, (_) => AnalysisDraft(risk: risk));
        case ChatClauseEvent(:final clause):
          _updateAnalysis(
            assistantId,
            (draft) => draft.copyWith(clauses: [...draft.clauses, clause]),
          );
        case ChatKeyDatesEvent(:final keyDates):
          _updateAnalysis(
            assistantId,
            (draft) => draft.copyWith(keyDates: keyDates),
          );
        case ChatExplanationEvent(:final md):
          _updateAnalysis(
            assistantId,
            (draft) => draft.copyWith(explanationMd: draft.explanationMd + md),
          );
        case ChatAnswerEvent(:final md):
          _updateMessage(
            assistantId,
            (message) => message is FollowUpMessage
                ? message.copyWith(markdown: message.markdown + md)
                : message,
          );
        case ChatReconnectEvent():
          _updateMessage(
            assistantId,
            (message) => switch (message) {
              AnalysisMessage() => message.copyWith(
                draft: const AnalysisDraft(),
              ),
              FollowUpMessage() => message.copyWith(markdown: ''),
              _ => message,
            },
          );
        case ChatDoneEvent(:final analysisId):
          _updateMessage(
            assistantId,
            (message) => switch (message) {
              AnalysisMessage() => message.copyWith(
                isComplete: true,
                analysisId: analysisId,
              ),
              FollowUpMessage() => message.copyWith(isComplete: true),
              _ => message,
            },
          );
          _clearSubmitted();
          _failedUserMessageId = null;
          emit(state.copyWith(isBusy: false));
          await _releaseTempFiles();
          return;
        case ChatErrorEvent(:final code, :final retryAt):
          _failJob(assistantId, code, retryAt: retryAt);
          return;
      }
    }

    if (!isClosed) _failJob(assistantId, ChatErrorCode.unknown);
  }

  /// Retries the failed action: a kept send (text/files), a failed export, or
  /// reopening the chat that failed to load.
  Future<void> retry() async {
    if (state.isBusy || state.isLoadingChat) return;

    final exportId = _failedExportId;
    if (exportId != null) {
      _failedExportId = null;
      await exportPdf(exportId);
      return;
    }

    if (state.pendingAttachments.isNotEmpty || state.failedSendText != null) {
      final failedUserMessageId = _failedUserMessageId;
      if (failedUserMessageId != null) {
        _failedUserMessageId = null;
        emit(
          state.copyWith(
            messages: state.messages
                .where((message) => message.id != failedUserMessageId)
                .toList(growable: false),
          ),
        );
      }
      await send(text: state.failedSendText ?? '');
      return;
    }

    final chatId = state.chatId ?? _requestedChatId;
    if (chatId != null) await openChat(chatId);
  }

  /// Downloads the stored analysis report and saves it through the platform
  /// save dialog. Returns true when saved; false on cancel or failure.
  Future<bool> exportPdf(String analysisId) async {
    if (state.isExportingPdf) return false;
    _failedExportId = null;
    emit(state.copyWith(isExportingPdf: true, errorCode: null));

    final result = await _repository.exportPdf(analysisId);
    if (isClosed) return false;
    switch (result) {
      case Success(:final value):
        try {
          final saved = await _pdfSaver.savePdf(
            fileName: _pdfFileName(analysisId),
            bytes: value,
          );
          if (isClosed) return false;
          emit(state.copyWith(isExportingPdf: false));
          return saved;
        } catch (_) {
          if (isClosed) return false;
          _failedExportId = analysisId;
          emit(
            state.copyWith(
              isExportingPdf: false,
              errorCode: ChatErrorCode.unknown,
            ),
          );
          return false;
        }
      case ResultFailure(:final failure):
        _failedExportId = analysisId;
        emit(
          state.copyWith(
            isExportingPdf: false,
            errorCode: chatErrorCodeOf(failure),
          ),
        );
        return false;
    }
  }

  static String _pdfFileName(String analysisId) {
    final safe = analysisId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
    return 'aqdy-report-$safe.pdf';
  }

  void _updateAnalysis(
    String messageId,
    AnalysisDraft Function(AnalysisDraft draft) update,
  ) {
    _updateMessage(
      messageId,
      (message) => message is AnalysisMessage
          ? message.copyWith(draft: update(message.draft))
          : message,
    );
  }

  void _updateMessage(
    String messageId,
    ChatMessage Function(ChatMessage message) update,
  ) {
    if (isClosed) return;
    emit(
      state.copyWith(
        messages: [
          for (final message in state.messages)
            message.id == messageId ? update(message) : message,
        ],
      ),
    );
  }

  void _failJob(String assistantId, ChatErrorCode code, {DateTime? retryAt}) {
    if (isClosed) return;
    final attachments = _submittedAttachments;
    final text = _submittedText;
    _failedUserMessageId = _submittedUserMessageId;
    _failedExportId = null;
    _clearSubmitted();
    emit(
      state.copyWith(
        messages: state.messages
            .where((message) => message.id != assistantId)
            .toList(growable: false),
        isBusy: false,
        errorCode: code,
        quotaResetAt: retryAt,
        pendingAttachments: attachments.isNotEmpty
            ? attachments
            : state.pendingAttachments,
        failedSendText: text ?? state.failedSendText,
      ),
    );
  }

  void _clearSubmitted() {
    _submittedText = null;
    _submittedAttachments = const [];
    _submittedUserMessageId = null;
  }

  Future<void> _releaseTempFiles() async {
    if (!_tempFilesPendingCleanup) return;
    _tempFilesPendingCleanup = false;
    try {
      await _releaseFiles?.call();
    } catch (_) {
      // Best effort: clearing cached files must not fail the chat.
    }
  }
}
