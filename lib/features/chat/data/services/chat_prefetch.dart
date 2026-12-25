import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/json_cache.dart';

/// Downloads the latest chats and their analyses into the offline cache.
///
/// Runs in the background, never shows an error, and stops at the first
/// failure except a 404 (which deletes that chat's cached group and moves on).
class ChatPrefetch {
  ChatPrefetch(this._source, this._cache);

  final ChatDataSource _source;
  final JsonCache? _cache;
  bool _running = false;

  /// Prefetches the latest 20 chats. Does nothing when a prefetch is already
  /// running or when no user cache is available.
  Future<void> prefetchRecent() async {
    if (_running) return;
    final cache = _cache?.open();
    if (cache == null) return;
    _running = true;
    try {
      final List<RecentChat> rows;
      try {
        rows = await _source.fetchRecentChats(limit: 20);
      } catch (_) {
        return;
      }
      for (final row in rows) {
        final group = 'chat_${row.chatId}';
        try {
          final saved = await cache.read(group, 'chat');
          if (saved != null &&
              _sameUpdatedAt(saved['updated_at'], row.updatedAt)) {
            continue;
          }
          final chat = await _source.fetchChat(row.chatId);
          if (_optionalString(chat['pending_job_id']) != null) continue;
          for (final analysisId in _analysisIds(chat)) {
            final name = 'analysis_$analysisId';
            final existing = await cache.read(group, name);
            if (existing != null) continue;
            final analysis = await _source.fetchAnalysis(
              row.chatId,
              analysisId,
            );
            final answerChatId =
                _optionalString(analysis['chat_id']) ?? row.chatId;
            await cache.write('chat_$answerChatId', name, analysis);
          }
          await cache.write(group, 'chat', {
            ...chat,
            'updated_at': row.updatedAt.toUtc().toIso8601String(),
          });
        } catch (error) {
          if (_isNotFound(error)) {
            await cache.deleteGroup(group);
            continue;
          }
          return;
        }
      }
    } catch (_) {
      // Prefetch is best effort and must never surface an error.
    } finally {
      _running = false;
    }
  }

  static bool _sameUpdatedAt(Object? raw, DateTime expected) {
    if (raw is! String) return false;
    final saved = DateTime.tryParse(raw);
    return saved != null && saved.isAtSameMomentAs(expected);
  }

  static List<String> _analysisIds(Map<String, dynamic> chat) {
    final rawMessages = chat['messages'];
    if (rawMessages is! List) return const [];
    final ids = <String>[];
    for (final raw in rawMessages) {
      if (raw is! Map) continue;
      final message = raw.cast<String, dynamic>();
      if (message['role'] != 'assistant' || message['kind'] != 'analysis') {
        continue;
      }
      final id = _optionalString(message['analysis_id']);
      if (id != null) ids.add(id);
    }
    return ids;
  }

  static bool _isNotFound(Object error) =>
      error is ServerException && error.statusCode == 404;

  static String? _optionalString(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}
