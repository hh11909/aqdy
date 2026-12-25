import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:equatable/equatable.dart';

/// One entry in the conversation.
sealed class ChatMessage extends Equatable {
  const ChatMessage({required this.id, required this.createdAt});

  final String id;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, createdAt];
}

/// A message written by the user, with the files picked for it.
final class UserMessage extends ChatMessage {
  const UserMessage({
    required super.id,
    required super.createdAt,
    this.text,
    this.attachments = const [],
    this.fileCount = 0,
  });

  /// Null when the user sent files without a question.
  final String? text;

  final List<ChatAttachment> attachments;

  /// Files attached to a message reopened from history. Names and sizes are
  /// not kept by the server, so only the count is known; 0 for messages sent
  /// in this session (see [attachments]).
  final int fileCount;

  @override
  List<Object?> get props => [...super.props, text, attachments, fileCount];
}

/// The parts of an analysis received so far while the job streams.
class AnalysisDraft extends Equatable {
  const AnalysisDraft({
    this.risk,
    this.clauses = const [],
    this.keyDates,
    this.explanationMd = '',
  });

  /// The `risk` event; null until it arrives.
  final AnalysisRisk? risk;

  /// One item per `clause` event.
  final List<FlaggedClause> clauses;

  /// The `key_dates` event; null until it arrives. An empty list is valid.
  final List<KeyDate>? keyDates;

  /// Concatenated `explanation` Markdown chunks.
  final String explanationMd;

  /// `key_dates` always follows every `clause` event.
  bool get clausesComplete => keyDates != null;

  AnalysisDraft copyWith({
    AnalysisRisk? risk,
    List<FlaggedClause>? clauses,
    List<KeyDate>? keyDates,
    String? explanationMd,
  }) {
    return AnalysisDraft(
      risk: risk ?? this.risk,
      clauses: clauses ?? this.clauses,
      keyDates: keyDates ?? this.keyDates,
      explanationMd: explanationMd ?? this.explanationMd,
    );
  }

  @override
  List<Object?> get props => [risk, clauses, keyDates, explanationMd];
}

/// An assistant answer with a full contract analysis.
final class AnalysisMessage extends ChatMessage {
  const AnalysisMessage({
    required super.id,
    required super.createdAt,
    this.draft = const AnalysisDraft(),
    this.isComplete = false,
    this.analysisId,
    this.loadFailed = false,
  });

  final AnalysisDraft draft;

  /// True once the `done` event arrived.
  final bool isComplete;

  /// Stored analysis id from the `done` event (for export PDF, F4).
  final String? analysisId;

  /// True when a stored analysis could not be loaded while reopening the chat.
  final bool loadFailed;

  AnalysisMessage copyWith({
    AnalysisDraft? draft,
    bool? isComplete,
    String? analysisId,
    bool? loadFailed,
  }) {
    return AnalysisMessage(
      id: id,
      createdAt: createdAt,
      draft: draft ?? this.draft,
      isComplete: isComplete ?? this.isComplete,
      analysisId: analysisId ?? this.analysisId,
      loadFailed: loadFailed ?? this.loadFailed,
    );
  }

  @override
  List<Object?> get props => [
    ...super.props,
    draft,
    isComplete,
    analysisId,
    loadFailed,
  ];
}

/// A plain Markdown answer to a follow-up question.
final class FollowUpMessage extends ChatMessage {
  const FollowUpMessage({
    required super.id,
    required super.createdAt,
    this.markdown = '',
    this.isComplete = false,
  });

  final String markdown;
  final bool isComplete;

  FollowUpMessage copyWith({String? markdown, bool? isComplete}) {
    return FollowUpMessage(
      id: id,
      createdAt: createdAt,
      markdown: markdown ?? this.markdown,
      isComplete: isComplete ?? this.isComplete,
    );
  }

  @override
  List<Object?> get props => [...super.props, markdown, isComplete];
}
