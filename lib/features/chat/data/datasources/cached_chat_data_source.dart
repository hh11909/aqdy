import 'dart:typed_data';

import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/json_cache.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';

/// Saves chats and analyses fetched from the server into the offline cache.
///
/// The cache is opened before each request so a sign-out during the request
/// makes the returned handle inert instead of writing into the next user's
/// cache.
class CachedChatDataSource implements ChatDataSource {
  const CachedChatDataSource(this._inner, this._cache);

  final ChatDataSource _inner;
  final JsonCache _cache;

  static String _group(String chatId) => 'chat_$chatId';

  static String _analysisName(String analysisId) => 'analysis_$analysisId';

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) async {
    final cache = _cache.open();
    final json = await _inner.fetchChat(chatId);
    if (cache != null) {
      await cache.write(_group(chatId), 'chat', json);
    }
    return json;
  }

  @override
  Future<Map<String, dynamic>> fetchAnalysis(
    String chatId,
    String analysisId,
  ) async {
    final cache = _cache.open();
    final name = _analysisName(analysisId);
    if (cache != null) {
      final saved = await cache.read(_group(chatId), name);
      if (saved != null) return saved;
    }
    final json = await _inner.fetchAnalysis(chatId, analysisId);
    if (cache != null) {
      final answerChatId = _optionalString(json['chat_id']) ?? chatId;
      await cache.write(_group(answerChatId), name, json);
    }
    return json;
  }

  @override
  Future<List<RecentChat>> fetchRecentChats({int limit = 20}) =>
      _inner.fetchRecentChats(limit: limit);

  @override
  Future<Map<String, dynamic>> sendMessage({
    String? chatId,
    String? text,
    required List<ChatAttachment> attachments,
  }) =>
      _inner.sendMessage(chatId: chatId, text: text, attachments: attachments);

  @override
  Stream<SseEvent> jobEvents(String jobId) => _inner.jobEvents(jobId);

  @override
  Future<Uint8List> exportAnalysisPdf(String analysisId) =>
      _inner.exportAnalysisPdf(analysisId);

  static String? _optionalString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}
