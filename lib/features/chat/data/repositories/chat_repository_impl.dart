import 'dart:typed_data';

import 'package:aqdy/core/error/failure_mapper.dart';
import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/json_cache.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_job.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/domain/repositories/chat_repository.dart';

/// Turns the raw endpoints and SSE events into domain results and events.
class ChatRepositoryImpl implements ChatRepository {
  const ChatRepositoryImpl(this._source, this._mapper, {this.cache});

  final ChatDataSource _source;
  final FailureMapper _mapper;
  final JsonCache? cache;

  @override
  Future<Result<ChatJob>> sendMessage({
    required String? chatId,
    required String? text,
    required List<ChatAttachment> attachments,
  }) async {
    try {
      final json = await _source.sendMessage(
        chatId: chatId,
        text: text,
        attachments: attachments,
      );
      return Result.success(_toJob(json));
    } catch (error) {
      return Result.failure(ChatFailure(chatErrorCodeOf(_mapper.map(error))));
    }
  }

  @override
  Future<Result<ChatConversation>> fetchChat(String chatId) async {
    final userCache = cache?.open();
    try {
      final json = await _source.fetchChat(chatId);
      return Result.success(await _toConversation(json));
    } catch (error) {
      final code = chatErrorCodeOf(_mapper.map(error));
      if (code == ChatErrorCode.notFound && userCache != null) {
        await userCache.deleteGroup('chat_$chatId');
      }
      return Result.failure(ChatFailure(code));
    }
  }

  @override
  Future<ChatConversation?> savedChat(String chatId) async {
    final userCache = cache?.open();
    if (userCache == null) return null;
    final group = 'chat_$chatId';
    try {
      final json = await userCache.read(group, 'chat');
      if (json == null) return null;
      final hadPendingJob = _optionalString(json['pending_job_id']) != null;
      final stripped = Map<String, dynamic>.from(json)
        ..['pending_job_id'] = null;
      var missingAnalysis = false;
      final conversation = await _toConversation(
        stripped,
        loadAnalysis: (analysisId) async {
          final analysis = await userCache.read(group, 'analysis_$analysisId');
          if (analysis == null) missingAnalysis = true;
          return analysis;
        },
      );
      if (missingAnalysis) return null;
      if (hadPendingJob && conversation.analysisFailed) {
        return ChatConversation(
          chatId: conversation.chatId,
          title: conversation.title,
          messages: conversation.messages,
          analysisFailed: false,
        );
      }
      return conversation;
    } catch (_) {
      return null;
    }
  }

  Future<ChatConversation> _toConversation(
    Map<String, dynamic> json, {
    Future<Map<String, dynamic>?> Function(String analysisId)? loadAnalysis,
  }) async {
    final chatId = _requiredString(json['chat_id']);
    final title = _string(json['title']);
    final rawMessages = json['messages'];
    if (rawMessages is! List) {
      throw const FormatException('Missing messages.');
    }
    final loader =
        loadAnalysis ??
        (String analysisId) => _fetchAnalysisOrNull(chatId, analysisId);
    final pending = <Future<ChatMessage>>[];
    for (final entry in rawMessages) {
      if (entry is! Map) {
        throw const FormatException('Invalid message.');
      }
      pending.add(
        _toMessage(entry.cast<String, dynamic>(), loadAnalysis: loader),
      );
    }
    final messages = await Future.wait(pending);
    final pendingJobId = _optionalString(json['pending_job_id']);
    // A stored analysis message without an analysis id is either a failed job
    // or belongs to a job that is still running (the cubit adds its own
    // streaming placeholder for that case). Never show it as a saved skeleton.
    final savedMessages = List<ChatMessage>.unmodifiable(
      messages.where(
        (message) =>
            !(message is AnalysisMessage && message.analysisId == null),
      ),
    );
    final last = savedMessages.isEmpty ? null : savedMessages.last;
    return ChatConversation(
      chatId: chatId,
      title: title,
      messages: savedMessages,
      pendingJobId: pendingJobId,
      pendingJobKind: pendingJobId == null
          ? null
          : last is UserMessage && last.fileCount > 0
          ? ChatJobKind.analysis
          : ChatJobKind.followUp,
      analysisFailed: pendingJobId == null && _hasUnresolvedAnalysis(messages),
    );
  }

  /// True when the latest analysis marker is a stored analysis message with no
  /// analysis id, or a user message with files and no analysis after it.
  static bool _hasUnresolvedAnalysis(List<ChatMessage> messages) {
    for (final message in messages.reversed) {
      if (message is AnalysisMessage) return message.analysisId == null;
      if (message is UserMessage && message.fileCount > 0) return true;
    }
    return false;
  }

  Future<ChatMessage> _toMessage(
    Map<String, dynamic> json, {
    required Future<Map<String, dynamic>?> Function(String analysisId)
    loadAnalysis,
  }) async {
    final id = _requiredString(json['message_id']);
    final createdAt = _requiredDate(json['created_at']);
    final role = _string(json['role']);
    if (role == 'user') {
      return UserMessage(
        id: id,
        createdAt: createdAt,
        text: _optionalString(json['text']),
        fileCount: _int(json['file_count']),
      );
    }
    if (role != 'assistant') {
      throw const FormatException('Unknown message role.');
    }
    final kind = _string(json['kind']);
    if (kind == 'analysis') {
      final analysisId = _optionalString(json['analysis_id']);
      if (analysisId == null) {
        // The analysis is still being produced; nothing stored yet.
        return AnalysisMessage(id: id, createdAt: createdAt);
      }
      final analysis = await loadAnalysis(analysisId);
      if (analysis == null) {
        return AnalysisMessage(
          id: id,
          createdAt: createdAt,
          analysisId: analysisId,
          loadFailed: true,
        );
      }
      return AnalysisMessage(
        id: id,
        createdAt: createdAt,
        draft: _toDraft(analysis),
        isComplete: true,
        analysisId: analysisId,
      );
    }
    if (kind == 'follow_up') {
      return FollowUpMessage(
        id: id,
        createdAt: createdAt,
        markdown: _string(json['md']),
        isComplete: true,
      );
    }
    throw const FormatException('Unknown assistant message kind.');
  }

  Future<Map<String, dynamic>?> _fetchAnalysisOrNull(
    String chatId,
    String analysisId,
  ) async {
    try {
      return await _source.fetchAnalysis(chatId, analysisId);
    } catch (_) {
      return null;
    }
  }

  static AnalysisDraft _toDraft(Map<String, dynamic> analysis) {
    final rawClauses = analysis['flagged_clauses'];
    final clauses = <FlaggedClause>[];
    if (rawClauses is List) {
      for (final entry in rawClauses) {
        if (entry is Map) {
          clauses.add(_parseClause(entry.cast<String, dynamic>()));
        }
      }
    }
    return AnalysisDraft(
      risk: _parseRisk(analysis),
      clauses: List.unmodifiable(clauses),
      keyDates: _parseKeyDates(analysis['key_dates']),
      explanationMd: _string(analysis['explanation_md']),
    );
  }

  @override
  Stream<ChatEvent> jobEvents(String jobId) async* {
    try {
      await for (final event in _source.jobEvents(jobId)) {
        final parsed = _parse(event);
        if (parsed == null) continue;
        yield parsed;
        if (parsed is ChatDoneEvent || parsed is ChatErrorEvent) return;
      }
    } catch (error) {
      yield ChatErrorEvent(chatErrorCodeOf(_mapper.map(error)));
    }
  }

  @override
  Future<Result<Uint8List>> exportPdf(String analysisId) async {
    try {
      final bytes = await _source.exportAnalysisPdf(analysisId);
      return Result.success(bytes);
    } catch (error) {
      return Result.failure(ChatFailure(chatErrorCodeOf(_mapper.map(error))));
    }
  }

  static ChatJob _toJob(Map<String, dynamic> json) {
    final chatId = _requiredString(json['chat_id']);
    final messageId = _requiredString(json['message_id']);
    final jobId = _requiredString(json['job_id']);
    final kind = switch (json['kind']) {
      'analysis' => ChatJobKind.analysis,
      'follow_up' => ChatJobKind.followUp,
      _ => throw const FormatException('Unknown job kind.'),
    };
    return ChatJob(
      chatId: chatId,
      messageId: messageId,
      jobId: jobId,
      kind: kind,
    );
  }

  static ChatEvent? _parse(SseEvent event) {
    final data = event.data;
    return switch (event.name) {
      'risk' => ChatRiskEvent(_parseRisk(data)),
      'clause' => ChatClauseEvent(_parseClause(data)),
      'key_dates' => ChatKeyDatesEvent(_parseKeyDates(data['key_dates'])),
      'explanation' => ChatExplanationEvent(_string(data['md'])),
      'answer' => ChatAnswerEvent(_string(data['md'])),
      'reconnect' => const ChatReconnectEvent(),
      'done' => ChatDoneEvent(
        analysisId: _optionalString(data['analysis_id']),
        messageId: _optionalString(data['message_id']),
      ),
      'error' => ChatErrorEvent(
        chatErrorCodeFromName(_optionalString(data['code'])),
        retryAt: DateTime.tryParse(_optionalString(data['retry_at']) ?? ''),
      ),
      _ => null,
    };
  }

  static AnalysisRisk _parseRisk(Map<String, dynamic> data) {
    final parties = <Party>[];
    final rawParties = data['parties'];
    if (rawParties is List) {
      for (final entry in rawParties) {
        if (entry is Map) {
          parties.add(
            Party(
              role: _string(entry['role']),
              description: _string(entry['description']),
            ),
          );
        }
      }
    }

    final rawBalance = data['party_balance'];
    final balance = rawBalance is Map ? rawBalance : const {};
    final favoredIndex = _parseFavors(balance['favors']);

    return AnalysisRisk(
      contractTitle: _string(data['contract_title']),
      riskLevel: switch (_string(data['risk_level'])) {
        'safe' => RiskLevel.safe,
        'caution' => RiskLevel.caution,
        'danger' => RiskLevel.danger,
        _ => RiskLevel.caution,
      },
      summary: _string(data['summary']),
      parties: List.unmodifiable(parties),
      partyBalance: PartyBalance(
        favoredIndex: favoredIndex,
        reason: _string(balance['reason']),
      ),
      contractLanguage: switch (_string(data['contract_language'])) {
        'ar' => ContractLanguage.arabic,
        'en' => ContractLanguage.english,
        _ => null,
      },
    );
  }

  static int? _parseFavors(Object? raw) {
    if (raw == 'balanced') return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  static FlaggedClause _parseClause(Map<String, dynamic> data) {
    return FlaggedClause(
      title: _string(data['title']),
      quote: _string(data['quote']),
      issue: _string(data['issue']),
      suggestion: _string(data['suggestion']),
      severity: switch (_string(data['severity'])) {
        'low' => ClauseSeverity.low,
        'medium' => ClauseSeverity.medium,
        'high' => ClauseSeverity.high,
        _ => ClauseSeverity.medium,
      },
      category: switch (_string(data['category'])) {
        'payment' => ClauseCategory.payment,
        'termination' => ClauseCategory.termination,
        'penalty' => ClauseCategory.penalty,
        'liability' => ClauseCategory.liability,
        'renewal' => ClauseCategory.renewal,
        'confidentiality' => ClauseCategory.confidentiality,
        'non_compete' => ClauseCategory.nonCompete,
        'jurisdiction' => ClauseCategory.jurisdiction,
        'hidden_fee' => ClauseCategory.hiddenFee,
        _ => ClauseCategory.other,
      },
    );
  }

  static List<KeyDate> _parseKeyDates(Object? raw) {
    if (raw is! List) return const [];
    final dates = <KeyDate>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      dates.add(
        KeyDate(
          label: _string(entry['label']),
          date: _string(entry['date']),
          kind: switch (_string(entry['kind'])) {
            'renewal' => KeyDateKind.renewal,
            'notice' => KeyDateKind.notice,
            'payment' => KeyDateKind.payment,
            _ => KeyDateKind.end,
          },
        ),
      );
    }
    return List.unmodifiable(dates);
  }

  static String _string(Object? value) => value is String ? value : '';

  static String? _optionalString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static DateTime _requiredDate(Object? value) {
    if (value is String) return DateTime.parse(value).toLocal();
    throw const FormatException('Missing required date.');
  }

  static String _requiredString(Object? value) {
    if (value is String && value.isNotEmpty) return value;
    throw const FormatException('Missing required string.');
  }
}
