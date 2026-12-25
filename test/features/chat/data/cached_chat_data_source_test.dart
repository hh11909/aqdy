import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/features/chat/data/datasources/cached_chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_json_cache.dart';

class _StubSource implements ChatDataSource {
  Map<String, dynamic>? chatResponse;
  Object? chatError;
  Map<String, dynamic>? analysisResponse;
  Object? analysisError;
  List<RecentChat> recentChats = const [];
  Object? recentError;
  final chatCalls = <String>[];
  final analysisCalls = <(String, String)>[];
  int? openCallsAtChatFetch;
  int? openCallsAtAnalysisFetch;
  FakeJsonCache? cache;

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) async {
    chatCalls.add(chatId);
    openCallsAtChatFetch = cache?.openCalls;
    if (chatError != null) throw chatError!;
    return chatResponse!;
  }

  @override
  Future<Map<String, dynamic>> fetchAnalysis(
    String chatId,
    String analysisId,
  ) async {
    analysisCalls.add((chatId, analysisId));
    openCallsAtAnalysisFetch = cache?.openCalls;
    if (analysisError != null) throw analysisError!;
    return analysisResponse!;
  }

  @override
  Future<List<RecentChat>> fetchRecentChats({int limit = 20}) async {
    if (recentError != null) throw recentError!;
    return recentChats;
  }

  @override
  Future<Map<String, dynamic>> sendMessage({
    String? chatId,
    String? text,
    required List<ChatAttachment> attachments,
  }) async => const {};

  @override
  Stream<SseEvent> jobEvents(String jobId) => const Stream.empty();

  @override
  Future<Uint8List> exportAnalysisPdf(String analysisId) async => Uint8List(0);
}

void main() {
  late _StubSource inner;
  late FakeJsonCache cache;
  late CachedChatDataSource source;

  const chat = {
    'chat_id': 'chat-1',
    'title': 'Lease',
    'created_at': '2026-12-17T10:00:00Z',
    'messages': <Object>[],
    'pending_job_id': null,
  };

  const analysis = {
    'analysis_id': 'analysis-1',
    'chat_id': 'chat-1',
    'risk_level': 'danger',
  };

  setUp(() {
    inner = _StubSource();
    cache = FakeJsonCache();
    inner.cache = cache;
    source = CachedChatDataSource(inner, cache);
  });

  group('fetchChat', () {
    test('opens the cache before the request and saves the raw JSON', () async {
      inner.chatResponse = chat;

      final json = await source.fetchChat('chat-1');

      expect(json, chat);
      expect(inner.openCallsAtChatFetch, 1);
      expect(cache.raw('chat_chat-1', 'chat'), chat);
    });

    test('saves a chat that still has a pending job', () async {
      final pending = {...chat, 'pending_job_id': 'job-1'};
      inner.chatResponse = pending;

      await source.fetchChat('chat-1');

      expect(cache.raw('chat_chat-1', 'chat'), pending);
    });

    test('does not write when the request fails', () async {
      inner.chatError = const NetworkException('offline');

      await expectLater(
        source.fetchChat('chat-1'),
        throwsA(isA<NetworkException>()),
      );

      expect(cache.raw('chat_chat-1', 'chat'), isNull);
    });
  });

  group('fetchAnalysis', () {
    test('returns a saved analysis without calling the server', () async {
      cache.seed('chat_chat-1', 'analysis_analysis-1', analysis);

      final json = await source.fetchAnalysis('chat-1', 'analysis-1');

      expect(json, analysis);
      expect(inner.analysisCalls, isEmpty);
      expect(cache.openCalls, 1);
    });

    test('fetches and saves using the chat id from the answer', () async {
      inner.analysisResponse = {...analysis, 'chat_id': 'chat-2'};

      final json = await source.fetchAnalysis('chat-1', 'analysis-1');

      expect(json, inner.analysisResponse);
      expect(inner.openCallsAtAnalysisFetch, 1);
      expect(
        cache.raw('chat_chat-2', 'analysis_analysis-1'),
        inner.analysisResponse,
      );
    });

    test('falls back to the passed chat id when the answer has none', () async {
      inner.analysisResponse = {
        'analysis_id': 'analysis-1',
        'risk_level': 'danger',
      };

      await source.fetchAnalysis('chat-1', 'analysis-1');

      expect(
        cache.raw('chat_chat-1', 'analysis_analysis-1'),
        inner.analysisResponse,
      );
    });

    test('does not write when the request fails', () async {
      inner.analysisError = const ServerException('missing', statusCode: 404);

      await expectLater(
        source.fetchAnalysis('chat-1', 'analysis-1'),
        throwsA(isA<ServerException>()),
      );

      expect(cache.raw('chat_chat-1', 'analysis_analysis-1'), isNull);
    });
  });

  test('delegates recent chats to the inner source', () async {
    final recent = [
      RecentChat(chatId: 'chat-1', updatedAt: DateTime.utc(2026, 12, 17)),
    ];
    inner.recentChats = recent;

    expect(await source.fetchRecentChats(limit: 20), recent);
  });
}
