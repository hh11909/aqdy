import 'dart:async';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/data/services/chat_prefetch.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_json_cache.dart';

class _StubSource implements ChatDataSource {
  List<RecentChat> recentChats = const [];
  Object? recentError;
  Completer<void>? recentGate;
  final chats = <String, Map<String, dynamic>>{};
  final chatErrors = <String, Object>{};
  final analyses = <String, Map<String, dynamic>>{};
  final analysisErrors = <String, Object>{};
  final calls = <String>[];
  FakeJsonCache? cache;
  int? openCallsAtRecent;
  int? lastLimit;

  @override
  Future<List<RecentChat>> fetchRecentChats({int limit = 20}) async {
    calls.add('recent:$limit');
    lastLimit = limit;
    openCallsAtRecent = cache?.openCalls;
    final gate = recentGate;
    if (gate != null) await gate.future;
    if (recentError != null) throw recentError!;
    return recentChats;
  }

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) async {
    calls.add('chat:$chatId');
    final error = chatErrors[chatId];
    if (error != null) throw error;
    return chats[chatId]!;
  }

  @override
  Future<Map<String, dynamic>> fetchAnalysis(
    String chatId,
    String analysisId,
  ) async {
    calls.add('analysis:$chatId:$analysisId');
    final error = analysisErrors[analysisId];
    if (error != null) throw error;
    return analyses[analysisId]!;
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

Map<String, dynamic> _chatJson(
  String chatId, {
  String? pendingJobId,
  List<String> analysisIds = const [],
}) => {
  'chat_id': chatId,
  'title': 'Lease $chatId',
  'created_at': '2026-12-17T10:00:00Z',
  'messages': [
    for (final id in analysisIds)
      {
        'message_id': 'msg-$id',
        'role': 'assistant',
        'kind': 'analysis',
        'analysis_id': id,
        'created_at': '2026-12-17T10:01:00Z',
      },
  ],
  'pending_job_id': pendingJobId,
};

Map<String, dynamic> _analysisJson(String chatId, String analysisId) => {
  'analysis_id': analysisId,
  'chat_id': chatId,
  'risk_level': 'danger',
};

void main() {
  late _StubSource source;
  late FakeJsonCache cache;
  late ChatPrefetch prefetch;

  final updatedAt = DateTime.utc(2026, 12, 17, 10);

  setUp(() {
    source = _StubSource();
    cache = FakeJsonCache();
    source.cache = cache;
    prefetch = ChatPrefetch(source, cache);
  });

  test('requests the latest 20 chats and saves chats and analyses', () async {
    source.recentChats = [
      RecentChat(chatId: 'chat-1', updatedAt: updatedAt),
      RecentChat(chatId: 'chat-2', updatedAt: updatedAt),
    ];
    source.chats['chat-1'] = _chatJson('chat-1', analysisIds: ['analysis-1']);
    source.chats['chat-2'] = _chatJson('chat-2');
    source.analyses['analysis-1'] = _analysisJson('chat-1', 'analysis-1');

    await prefetch.prefetchRecent();

    expect(source.lastLimit, 20);
    expect(source.openCallsAtRecent, 1);
    expect(source.calls, [
      'recent:20',
      'chat:chat-1',
      'analysis:chat-1:analysis-1',
      'chat:chat-2',
    ]);
    expect(cache.raw('chat_chat-1', 'chat'), {
      ..._chatJson('chat-1', analysisIds: ['analysis-1']),
      'updated_at': updatedAt.toIso8601String(),
    });
    expect(
      cache.raw('chat_chat-1', 'analysis_analysis-1'),
      _analysisJson('chat-1', 'analysis-1'),
    );
    expect(cache.raw('chat_chat-2', 'chat'), {
      ..._chatJson('chat-2'),
      'updated_at': updatedAt.toIso8601String(),
    });
  });

  test('skips a chat whose saved updated_at is unchanged', () async {
    source.recentChats = [
      RecentChat(chatId: 'chat-1', updatedAt: updatedAt),
      RecentChat(chatId: 'chat-2', updatedAt: updatedAt),
    ];
    cache.seed('chat_chat-1', 'chat', {
      ..._chatJson('chat-1'),
      'updated_at': '2026-12-17T10:00:00Z',
    });
    source.chats['chat-2'] = _chatJson('chat-2');

    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20', 'chat:chat-2']);
    expect(cache.raw('chat_chat-2', 'chat'), isNotNull);
  });

  test('updates a chat whose updated_at changed', () async {
    source.recentChats = [RecentChat(chatId: 'chat-1', updatedAt: updatedAt)];
    cache.seed('chat_chat-1', 'chat', {
      ..._chatJson('chat-1'),
      'updated_at': '2026-12-16T10:00:00Z',
    });
    source.chats['chat-1'] = _chatJson('chat-1', analysisIds: ['analysis-1']);
    source.analyses['analysis-1'] = _analysisJson('chat-1', 'analysis-1');

    await prefetch.prefetchRecent();

    expect(source.calls, [
      'recent:20',
      'chat:chat-1',
      'analysis:chat-1:analysis-1',
    ]);
    expect(
      cache.raw('chat_chat-1', 'chat')!['updated_at'],
      updatedAt.toIso8601String(),
    );
  });

  test('does not save a chat that still has a pending job', () async {
    source.recentChats = [RecentChat(chatId: 'chat-1', updatedAt: updatedAt)];
    source.chats['chat-1'] = _chatJson(
      'chat-1',
      pendingJobId: 'job-1',
      analysisIds: ['analysis-1'],
    );
    source.analyses['analysis-1'] = _analysisJson('chat-1', 'analysis-1');

    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20', 'chat:chat-1']);
    expect(cache.raw('chat_chat-1', 'chat'), isNull);
    expect(cache.raw('chat_chat-1', 'analysis_analysis-1'), isNull);
  });

  test('keeps an older copy when the fresh chat has a pending job', () async {
    source.recentChats = [RecentChat(chatId: 'chat-1', updatedAt: updatedAt)];
    final old = {..._chatJson('chat-1'), 'updated_at': '2026-12-16T10:00:00Z'};
    cache.seed('chat_chat-1', 'chat', old);
    source.chats['chat-1'] = _chatJson('chat-1', pendingJobId: 'job-1');

    await prefetch.prefetchRecent();

    expect(cache.raw('chat_chat-1', 'chat'), old);
  });

  test('uses a saved analysis instead of fetching it again', () async {
    source.recentChats = [RecentChat(chatId: 'chat-1', updatedAt: updatedAt)];
    source.chats['chat-1'] = _chatJson('chat-1', analysisIds: ['analysis-1']);
    cache.seed(
      'chat_chat-1',
      'analysis_analysis-1',
      _analysisJson('chat-1', 'analysis-1'),
    );

    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20', 'chat:chat-1']);
    expect(
      cache.raw('chat_chat-1', 'chat')!['updated_at'],
      updatedAt.toIso8601String(),
    );
  });

  test('continues after a 404 and deletes that chat group', () async {
    source.recentChats = [
      RecentChat(chatId: 'chat-1', updatedAt: updatedAt),
      RecentChat(chatId: 'chat-2', updatedAt: updatedAt),
    ];
    cache.seed('chat_chat-1', 'chat', _chatJson('chat-1'));
    source.chatErrors['chat-1'] = const ServerException(
      'missing',
      statusCode: 404,
    );
    source.chats['chat-2'] = _chatJson('chat-2');

    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20', 'chat:chat-1', 'chat:chat-2']);
    expect(cache.raw('chat_chat-1', 'chat'), isNull);
    expect(cache.deletedGroups, contains('chat_chat-1'));
    expect(cache.raw('chat_chat-2', 'chat'), isNotNull);
  });

  test('continues after a 404 on an analysis and deletes the group', () async {
    source.recentChats = [
      RecentChat(chatId: 'chat-1', updatedAt: updatedAt),
      RecentChat(chatId: 'chat-2', updatedAt: updatedAt),
    ];
    source.chats['chat-1'] = _chatJson('chat-1', analysisIds: ['analysis-1']);
    source.analysisErrors['analysis-1'] = const ServerException(
      'missing',
      statusCode: 404,
    );
    source.chats['chat-2'] = _chatJson('chat-2');

    await prefetch.prefetchRecent();

    expect(source.calls, [
      'recent:20',
      'chat:chat-1',
      'analysis:chat-1:analysis-1',
      'chat:chat-2',
    ]);
    expect(cache.raw('chat_chat-1', 'chat'), isNull);
    expect(cache.deletedGroups, contains('chat_chat-1'));
    expect(cache.raw('chat_chat-2', 'chat'), isNotNull);
  });

  test('stops at the first non-404 failure without throwing', () async {
    source.recentChats = [
      RecentChat(chatId: 'chat-1', updatedAt: updatedAt),
      RecentChat(chatId: 'chat-2', updatedAt: updatedAt),
    ];
    source.chatErrors['chat-1'] = const NetworkException('offline');
    source.chats['chat-2'] = _chatJson('chat-2');

    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20', 'chat:chat-1']);
    expect(cache.raw('chat_chat-2', 'chat'), isNull);
  });

  test('stops when the recent chats list fails', () async {
    source.recentError = const NetworkException('offline');

    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20']);
  });

  test('ignores a call while a prefetch is already running', () async {
    source.recentGate = Completer<void>();
    source.recentChats = [RecentChat(chatId: 'chat-1', updatedAt: updatedAt)];
    source.chats['chat-1'] = _chatJson('chat-1');

    final first = prefetch.prefetchRecent();
    await Future<void>.delayed(Duration.zero);
    await prefetch.prefetchRecent();

    expect(source.calls, ['recent:20']);
    source.recentGate!.complete();
    await first;
    expect(cache.raw('chat_chat-1', 'chat'), isNotNull);
  });

  test('does nothing when the cache is missing or signed out', () async {
    source.recentChats = [RecentChat(chatId: 'chat-1', updatedAt: updatedAt)];
    source.chats['chat-1'] = _chatJson('chat-1');

    await ChatPrefetch(source, null).prefetchRecent();
    expect(source.calls, isEmpty);

    cache.signedOut = true;
    await prefetch.prefetchRecent();
    expect(source.calls, isEmpty);
  });
}
