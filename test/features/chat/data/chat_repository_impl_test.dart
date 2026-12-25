import 'dart:async';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/error/failure_mapper.dart';
import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/data/repositories/chat_repository_impl.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_job.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_json_cache.dart';
import '../helpers/fakes.dart';

class _StubSource implements ChatDataSource {
  Map<String, dynamic>? sendResponse;
  Object? sendError;
  Stream<SseEvent> events = const Stream<SseEvent>.empty();
  Map<String, Object?>? lastSend;
  String? lastJobId;
  Uint8List? exportResponse;
  Object? exportError;
  String? lastExportAnalysisId;
  Map<String, dynamic>? chatResponse;
  Object? chatError;
  final analysisResponses = <String, Map<String, dynamic>>{};
  final analysisErrors = <String, Object>{};
  final analysisGates = <String, Completer<void>>{};
  String? lastChatId;
  final analysisCalls = <String>[];
  FakeJsonCache? cache;
  int? openCallsAtFetchChat;

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) async {
    lastChatId = chatId;
    openCallsAtFetchChat = cache?.openCalls;
    if (chatError != null) throw chatError!;
    return chatResponse!;
  }

  @override
  Future<Map<String, dynamic>> fetchAnalysis(
    String chatId,
    String analysisId,
  ) async {
    analysisCalls.add(analysisId);
    final gate = analysisGates[analysisId];
    if (gate != null) await gate.future;
    final error = analysisErrors[analysisId];
    if (error != null) throw error;
    return analysisResponses[analysisId]!;
  }

  @override
  Future<List<RecentChat>> fetchRecentChats({int limit = 20}) async => const [];

  @override
  Future<Map<String, dynamic>> sendMessage({
    String? chatId,
    String? text,
    required List<ChatAttachment> attachments,
  }) async {
    lastSend = {'chatId': chatId, 'text': text, 'attachments': attachments};
    if (sendError != null) throw sendError!;
    return sendResponse!;
  }

  @override
  Stream<SseEvent> jobEvents(String jobId) {
    lastJobId = jobId;
    return events;
  }

  @override
  Future<Uint8List> exportAnalysisPdf(String analysisId) async {
    lastExportAnalysisId = analysisId;
    if (exportError != null) throw exportError!;
    return exportResponse!;
  }
}

T _success<T>(Result<T> result) => switch (result) {
  Success(:final value) => value,
  ResultFailure(:final failure) => throw StateError('Failure: $failure'),
};

void main() {
  late _StubSource source;
  late ChatRepositoryImpl repository;

  setUp(() {
    source = _StubSource();
    repository = ChatRepositoryImpl(source, const FailureMapper());
  });

  group('sendMessage', () {
    const response = {
      'chat_id': 'chat-1',
      'message_id': 'message-1',
      'job_id': 'job-1',
      'kind': 'analysis',
    };

    test('returns the job and passes the arguments through', () async {
      source.sendResponse = response;

      final result = await repository.sendMessage(
        chatId: 'chat-1',
        text: 'Check this',
        attachments: const [pdfAttachment],
      );

      expect(
        result,
        const Result.success(
          ChatJob(
            chatId: 'chat-1',
            messageId: 'message-1',
            jobId: 'job-1',
            kind: ChatJobKind.analysis,
          ),
        ),
      );
      expect(source.lastSend, {
        'chatId': 'chat-1',
        'text': 'Check this',
        'attachments': const [pdfAttachment],
      });
    });

    test('parses a follow-up job kind', () async {
      source.sendResponse = {
        'chat_id': 'chat-1',
        'message_id': 'message-2',
        'job_id': 'job-2',
        'kind': 'follow_up',
      };

      final result = await repository.sendMessage(
        chatId: 'chat-1',
        text: 'What now?',
        attachments: const [],
      );

      expect(
        result,
        const Result.success(
          ChatJob(
            chatId: 'chat-1',
            messageId: 'message-2',
            jobId: 'job-2',
            kind: ChatJobKind.followUp,
          ),
        ),
      );
    });

    test('maps HTTP statuses and network errors to chat codes', () async {
      final cases = <(Object, ChatErrorCode)>[
        (
          ServerException('bad', statusCode: 400),
          ChatErrorCode.validationFailed,
        ),
        (ServerException('bad', statusCode: 401), ChatErrorCode.unauthorized),
        (
          ServerException('bad', statusCode: 403),
          ChatErrorCode.planLimitReached,
        ),
        (ServerException('bad', statusCode: 404), ChatErrorCode.notFound),
        (ServerException('bad', statusCode: 413), ChatErrorCode.fileTooLarge),
        (
          ServerException('bad', statusCode: 415),
          ChatErrorCode.invalidFileType,
        ),
        (ServerException('bad', statusCode: 429), ChatErrorCode.rateLimited),
        (ServerException('bad', statusCode: 500), ChatErrorCode.internal),
        (
          ServerException('waking', statusCode: 502),
          ChatErrorCode.serviceUnavailable,
        ),
        (
          ServerException('waking', statusCode: 503),
          ChatErrorCode.serviceUnavailable,
        ),
        (NetworkException('offline'), ChatErrorCode.network),
        (StateError('unexpected'), ChatErrorCode.unknown),
      ];

      for (final (error, expectedCode) in cases) {
        source.sendError = error;
        final result = await repository.sendMessage(
          chatId: null,
          text: 'hi',
          attachments: const [],
        );
        expect(
          result,
          Result<ChatJob>.failure(ChatFailure(expectedCode)),
          reason: '$error',
        );
      }
    });

    test('a malformed 202 body becomes an unknown failure', () async {
      source.sendResponse = {'chat_id': '', 'kind': 'analysis'};

      final result = await repository.sendMessage(
        chatId: null,
        text: 'hi',
        attachments: const [],
      );

      expect(
        result,
        const Result<ChatJob>.failure(ChatFailure(ChatErrorCode.unknown)),
      );
    });
  });

  group('jobEvents', () {
    test('parses analysis events in order into typed domain events', () async {
      source.events = Stream.fromIterable(const [
        SseEvent(
          name: 'risk',
          data: {
            'contract_title': 'Lease',
            'contract_type': 'rental',
            'contract_language': 'en',
            'user_side': 'tenant',
            'risk_level': 'danger',
            'summary': 'One sided lease.',
            'parties': [
              {'role': 'Landlord', 'description': 'Owns the flat.'},
              {'role': 'Tenant', 'description': 'Rents the flat.'},
            ],
            'party_balance': {'favors': 0, 'reason': 'Favors the landlord.'},
          },
        ),
        SseEvent(
          name: 'clause',
          data: {
            'title': 'Late payment penalty',
            'quote': 'A late fee applies.',
            'issue': 'The fee is too high.',
            'suggestion': 'Cap the fee at 2%.',
            'severity': 'high',
            'category': 'hidden_fee',
          },
        ),
        SseEvent(
          name: 'key_dates',
          data: {
            'key_dates': [
              {'label': 'Renewal', 'date': '2027-06-30', 'kind': 'renewal'},
            ],
          },
        ),
        SseEvent(name: 'explanation', data: {'md': 'First '}),
        SseEvent(name: 'explanation', data: {'md': 'second.'}),
        SseEvent(
          name: 'done',
          data: {'analysis_id': 'analysis-1', 'message_id': 'msg-1'},
        ),
        // Anything after a terminal event is ignored.
        SseEvent(name: 'answer', data: {'md': 'ignored'}),
      ]);

      final events = await repository.jobEvents('job-1').toList();

      expect(source.lastJobId, 'job-1');
      expect(events, hasLength(6));
      final risk = (events[0] as ChatRiskEvent).risk;
      expect(risk.contractTitle, 'Lease');
      expect(risk.contractLanguage, ContractLanguage.english);
      expect(risk.riskLevel, RiskLevel.danger);
      expect(risk.summary, 'One sided lease.');
      expect(risk.parties.map((p) => p.role), ['Landlord', 'Tenant']);
      expect(risk.partyBalance.favoredIndex, 0);
      expect(risk.favoredRole, 'Landlord');
      expect(risk.partyBalance.reason, 'Favors the landlord.');

      final clause = (events[1] as ChatClauseEvent).clause;
      expect(clause.title, 'Late payment penalty');
      expect(clause.quote, 'A late fee applies.');
      expect(clause.issue, 'The fee is too high.');
      expect(clause.suggestion, 'Cap the fee at 2%.');
      expect(clause.severity, ClauseSeverity.high);
      expect(clause.category, ClauseCategory.hiddenFee);

      final keyDates = (events[2] as ChatKeyDatesEvent).keyDates;
      expect(keyDates, hasLength(1));
      expect(keyDates.single.label, 'Renewal');
      expect(keyDates.single.date, '2027-06-30');
      expect(keyDates.single.kind, KeyDateKind.renewal);

      expect((events[3] as ChatExplanationEvent).md, 'First ');
      expect((events[4] as ChatExplanationEvent).md, 'second.');
      expect(
        events[5],
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'msg-1'),
      );
    });

    test('parses balanced party_balance and missing lists', () async {
      source.events = Stream.fromIterable(const [
        SseEvent(
          name: 'risk',
          data: {
            'risk_level': 'safe',
            'party_balance': {'favors': 'balanced', 'reason': 'Even terms.'},
          },
        ),
        SseEvent(name: 'key_dates', data: {'key_dates': []}),
        SseEvent(name: 'done', data: {}),
      ]);

      final events = await repository.jobEvents('job-1').toList();

      final risk = (events.first as ChatRiskEvent).risk;
      expect(risk.riskLevel, RiskLevel.safe);
      expect(risk.contractLanguage, isNull);
      expect(risk.partyBalance.isBalanced, isTrue);
      expect(risk.parties, isEmpty);
      expect((events[1] as ChatKeyDatesEvent).keyDates, isEmpty);
      expect(events[2], const ChatDoneEvent());
    });

    test(
      'never defaults missing or unknown risk and severity to safe',
      () async {
        source.events = Stream.fromIterable(const [
          SseEvent(name: 'risk', data: {'risk_level': 'moderate'}),
          SseEvent(
            name: 'clause',
            data: {'title': 'Unknown', 'severity': 'critical'},
          ),
          SseEvent(name: 'clause', data: {'title': 'Missing'}),
          SseEvent(name: 'risk', data: <String, dynamic>{}),
          SseEvent(
            name: 'clause',
            data: <String, dynamic>{'title': 'Empty', 'severity': ''},
          ),
          SseEvent(name: 'done', data: {}),
        ]);

        final events = await repository.jobEvents('job-1').toList();

        expect((events[0] as ChatRiskEvent).risk.riskLevel, RiskLevel.caution);
        expect(
          (events[1] as ChatClauseEvent).clause.severity,
          ClauseSeverity.medium,
        );
        expect(
          (events[2] as ChatClauseEvent).clause.severity,
          ClauseSeverity.medium,
        );
        expect((events[3] as ChatRiskEvent).risk.riskLevel, RiskLevel.caution);
        expect(
          (events[4] as ChatClauseEvent).clause.severity,
          ClauseSeverity.medium,
        );
      },
    );

    test('parses follow-up answers and error events', () async {
      source.events = Stream.fromIterable(const [
        SseEvent(name: 'answer', data: {'md': 'Hello '}),
        SseEvent(name: 'answer', data: {'md': 'world'}),
        SseEvent(name: 'error', data: {'code': 'ai_failed', 'message': 'x'}),
        SseEvent(name: 'done', data: {}),
      ]);

      final events = await repository.jobEvents('job-1').toList();

      expect(events, const [
        ChatAnswerEvent('Hello '),
        ChatAnswerEvent('world'),
        ChatErrorEvent(ChatErrorCode.aiFailed),
      ]);
    });

    test('a quota_exhausted error carries its reset time', () async {
      source.events = Stream.fromIterable(const [
        SseEvent(
          name: 'error',
          data: {
            'code': 'quota_exhausted',
            'message': 'x',
            'retry_at': '2026-12-21T08:00:00Z',
          },
        ),
      ]);

      final events = await repository.jobEvents('job-1').toList();

      expect(events, [
        ChatErrorEvent(
          ChatErrorCode.quotaExhausted,
          retryAt: DateTime.utc(2026, 12, 21, 8),
        ),
      ]);
    });

    test('maps a reconnect marker before replayed events', () async {
      source.events = Stream.fromIterable(const [
        SseEvent(name: 'answer', data: {'md': 'Hello'}),
        SseEvent(name: 'reconnect', data: <String, dynamic>{}),
        SseEvent(name: 'answer', data: {'md': 'Hello'}),
        SseEvent(name: 'done', data: {}),
      ]);

      final events = await repository.jobEvents('job-1').toList();

      expect(events, const [
        ChatAnswerEvent('Hello'),
        ChatReconnectEvent(),
        ChatAnswerEvent('Hello'),
        ChatDoneEvent(),
      ]);
    });

    test('ignores unknown event names', () async {
      source.events = Stream.fromIterable(const [
        SseEvent(name: 'message', data: {'status': 'running'}),
        SseEvent(name: 'done', data: {}),
      ]);

      final events = await repository.jobEvents('job-1').toList();

      expect(events, const [ChatDoneEvent()]);
    });

    test('stream failures become ChatErrorEvent', () async {
      source.events = Stream<SseEvent>.error(
        const ServerException('down', statusCode: 500),
      );
      expect(await repository.jobEvents('job-1').toList(), const [
        ChatErrorEvent(ChatErrorCode.internal),
      ]);

      source.events = Stream<SseEvent>.error(const NetworkException('offline'));
      expect(await repository.jobEvents('job-1').toList(), const [
        ChatErrorEvent(ChatErrorCode.network),
      ]);
    });
  });

  group('fetchChat', () {
    Map<String, dynamic> storedAnalysis() => {
      'schema_version': 1,
      'prompt_version': 'analysis-1',
      'contract_title': 'Residential Lease',
      'contract_type': 'rental',
      'contract_language': 'en',
      'user_side': 'tenant',
      'risk_level': 'danger',
      'summary': 'One sided lease.',
      'parties': [
        {'role': 'Landlord', 'description': 'Owns the flat.'},
        {'role': 'Tenant', 'description': 'Rents the flat.'},
      ],
      'party_balance': {'favors': 0, 'reason': 'Favors the landlord.'},
      'flagged_clauses': [
        {
          'title': 'Late payment penalty',
          'quote': 'A late fee applies.',
          'issue': 'The fee is too high.',
          'suggestion': 'Cap the fee at 2%.',
          'severity': 'high',
          'category': 'hidden_fee',
        },
      ],
      'key_dates': [
        {'label': 'Renewal', 'date': '2027-06-30', 'kind': 'renewal'},
      ],
      'explanation_md': '## Summary\n\nOne sided.',
      'analysis_id': 'analysis-1',
      'chat_id': 'chat-1',
      'created_at': '2026-12-17T10:01:00Z',
    };

    Map<String, dynamic> savedChat({String? pendingJobId}) => {
      'chat_id': 'chat-1',
      'title': 'Residential Lease',
      'created_at': '2026-12-17T10:00:00Z',
      'messages': <dynamic>[
        {
          'message_id': 'msg-1',
          'role': 'user',
          'text': 'Review this',
          'file_count': 2,
          'created_at': '2026-12-17T10:00:00Z',
        },
        {
          'message_id': 'msg-2',
          'role': 'assistant',
          'kind': 'analysis',
          'analysis_id': 'analysis-1',
          'created_at': '2026-12-17T10:01:00Z',
        },
        {
          'message_id': 'msg-3',
          'role': 'user',
          'text': 'What about the deposit?',
          'file_count': 0,
          'created_at': '2026-12-17T10:02:00Z',
        },
        {
          'message_id': 'msg-4',
          'role': 'assistant',
          'kind': 'follow_up',
          'md': 'Ask for an itemized list.',
          'created_at': '2026-12-17T10:03:00Z',
        },
      ],
      'pending_job_id': pendingJobId,
    };

    test('maps messages and fetches each stored analysis', () async {
      source.chatResponse = savedChat();
      source.analysisResponses['analysis-1'] = storedAnalysis();

      final result = await repository.fetchChat('chat-1');

      expect(source.lastChatId, 'chat-1');
      expect(source.analysisCalls, ['analysis-1']);
      final conversation = _success(result);
      expect(conversation.chatId, 'chat-1');
      expect(conversation.title, 'Residential Lease');
      expect(conversation.pendingJobId, isNull);
      expect(conversation.pendingJobKind, isNull);
      expect(conversation.analysisFailed, isFalse);
      expect(conversation.messages, hasLength(4));

      final user = conversation.messages[0] as UserMessage;
      expect(user.id, 'msg-1');
      expect(user.text, 'Review this');
      expect(user.attachments, isEmpty);
      expect(user.fileCount, 2);
      expect(user.createdAt, DateTime.utc(2026, 12, 17, 10).toLocal());

      final analysis = conversation.messages[1] as AnalysisMessage;
      expect(analysis.id, 'msg-2');
      expect(analysis.analysisId, 'analysis-1');
      expect(analysis.isComplete, isTrue);
      final risk = analysis.draft.risk!;
      expect(risk.contractTitle, 'Residential Lease');
      expect(risk.riskLevel, RiskLevel.danger);
      expect(risk.parties.map((p) => p.role), ['Landlord', 'Tenant']);
      expect(risk.partyBalance.favoredIndex, 0);
      expect(analysis.draft.clauses.single.title, 'Late payment penalty');
      expect(analysis.draft.clauses.single.category, ClauseCategory.hiddenFee);
      expect(analysis.draft.keyDates!.single.kind, KeyDateKind.renewal);
      expect(analysis.draft.explanationMd, '## Summary\n\nOne sided.');

      final followUpQuestion = conversation.messages[2] as UserMessage;
      expect(followUpQuestion.fileCount, 0);

      final answer = conversation.messages[3] as FollowUpMessage;
      expect(answer.id, 'msg-4');
      expect(answer.markdown, 'Ask for an itemized list.');
      expect(answer.isComplete, isTrue);
      expect(answer.createdAt, DateTime.utc(2026, 12, 17, 10, 3).toLocal());
    });

    test('parses stored UTC created_at as local time', () async {
      source.chatResponse = savedChat();
      source.analysisResponses['analysis-1'] = storedAnalysis();

      final conversation = _success(await repository.fetchChat('chat-1'));

      expect(
        conversation.messages.every((message) => !message.createdAt.isUtc),
        isTrue,
      );
      final user = conversation.messages.first as UserMessage;
      expect(user.createdAt.isUtc, isFalse);
      expect(user.createdAt, DateTime.utc(2026, 12, 17, 10).toLocal());
      expect(
        user.createdAt.isAtSameMomentAs(DateTime.utc(2026, 12, 17, 10)),
        isTrue,
      );
    });

    test('derives the pending job kind from the last user message', () async {
      final analysisChat = savedChat(pendingJobId: 'job-9');
      analysisChat['messages'] = [
        {
          'message_id': 'msg-1',
          'role': 'user',
          'text': 'Review this',
          'file_count': 2,
          'created_at': '2026-12-17T10:00:00Z',
        },
      ];
      source.chatResponse = analysisChat;

      final analysisResult = _success(await repository.fetchChat('chat-1'));
      expect(analysisResult.pendingJobId, 'job-9');
      expect(analysisResult.pendingJobKind, ChatJobKind.analysis);
      expect(analysisResult.analysisFailed, isFalse);

      final followUpChat = savedChat(pendingJobId: 'job-10');
      followUpChat['messages'] = [
        {
          'message_id': 'msg-3',
          'role': 'user',
          'text': 'What about it?',
          'file_count': 0,
          'created_at': '2026-12-17T10:02:00Z',
        },
      ];
      source.chatResponse = followUpChat;

      final followUpResult = _success(await repository.fetchChat('chat-1'));
      expect(followUpResult.pendingJobId, 'job-10');
      expect(followUpResult.pendingJobKind, ChatJobKind.followUp);
      expect(followUpResult.analysisFailed, isFalse);
    });

    test(
      'a stored analysis without an analysis id marks the chat failed',
      () async {
        final chat = savedChat();
        (chat['messages'] as List)[1] = {
          'message_id': 'msg-2',
          'role': 'assistant',
          'kind': 'analysis',
          'analysis_id': null,
          'created_at': '2026-12-17T10:01:00Z',
        };
        source.chatResponse = chat;

        final conversation = _success(await repository.fetchChat('chat-1'));

        expect(source.analysisCalls, isEmpty);
        expect(conversation.analysisFailed, isTrue);
        expect(conversation.messages.whereType<AnalysisMessage>(), isEmpty);
      },
    );

    test(
      'a user file message without an analysis result marks the chat failed',
      () async {
        final chat = savedChat();
        chat['messages'] = [
          {
            'message_id': 'msg-1',
            'role': 'user',
            'text': 'Review this',
            'file_count': 2,
            'created_at': '2026-12-17T10:00:00Z',
          },
        ];
        source.chatResponse = chat;

        final conversation = _success(await repository.fetchChat('chat-1'));

        expect(conversation.analysisFailed, isTrue);
        expect(conversation.messages, hasLength(1));
        expect(conversation.pendingJobId, isNull);
      },
    );

    test(
      'an earlier failed analysis does not fail a chat with a later success',
      () async {
        final chat = savedChat();
        (chat['messages'] as List).insert(1, {
          'message_id': 'msg-failed',
          'role': 'assistant',
          'kind': 'analysis',
          'analysis_id': null,
          'created_at': '2026-12-17T10:00:30Z',
        });
        source.chatResponse = chat;
        source.analysisResponses['analysis-1'] = storedAnalysis();

        final conversation = _success(await repository.fetchChat('chat-1'));

        expect(conversation.analysisFailed, isFalse);
        expect(
          conversation.messages.whereType<AnalysisMessage>(),
          hasLength(1),
        );
      },
    );

    test('maps HTTP and network failures to chat codes', () async {
      final cases = <(Object, ChatErrorCode)>[
        (ServerException('missing', statusCode: 404), ChatErrorCode.notFound),
        (ServerException('bad', statusCode: 401), ChatErrorCode.unauthorized),
        (NetworkException('offline'), ChatErrorCode.network),
        (StateError('unexpected'), ChatErrorCode.unknown),
      ];

      for (final (error, expectedCode) in cases) {
        source.chatError = error;
        final result = await repository.fetchChat('chat-1');
        expect(
          result,
          Result<ChatConversation>.failure(ChatFailure(expectedCode)),
          reason: '$error',
        );
      }
    });

    test('a failed analysis fetch marks only that message as failed', () async {
      source.chatResponse = savedChat();
      source.analysisErrors['analysis-1'] = const NetworkException('offline');

      final conversation = _success(await repository.fetchChat('chat-1'));

      expect(conversation.analysisFailed, isFalse);
      expect(conversation.messages, hasLength(4));
      final failed = conversation.messages[1] as AnalysisMessage;
      expect(failed.id, 'msg-2');
      expect(failed.analysisId, 'analysis-1');
      expect(failed.loadFailed, isTrue);
      expect(failed.isComplete, isFalse);
      expect(conversation.messages[3], isA<FollowUpMessage>());
    });

    test('loads all stored analyses at the same time', () async {
      final chat = savedChat();
      final messages = chat['messages'] as List;
      messages.addAll([
        {
          'message_id': 'msg-5',
          'role': 'user',
          'text': 'And this one?',
          'file_count': 1,
          'created_at': '2026-12-17T10:04:00Z',
        },
        {
          'message_id': 'msg-6',
          'role': 'assistant',
          'kind': 'analysis',
          'analysis_id': 'analysis-2',
          'created_at': '2026-12-17T10:05:00Z',
        },
      ]);
      source.chatResponse = chat;
      source.analysisResponses['analysis-1'] = storedAnalysis();
      source.analysisResponses['analysis-2'] = storedAnalysis();
      final gate1 = Completer<void>();
      final gate2 = Completer<void>();
      source.analysisGates['analysis-1'] = gate1;
      source.analysisGates['analysis-2'] = gate2;

      final pending = repository.fetchChat('chat-1');
      await Future<void>.delayed(Duration.zero);

      expect(
        source.analysisCalls,
        unorderedEquals(['analysis-1', 'analysis-2']),
      );
      gate1.complete();
      gate2.complete();
      final conversation = _success(await pending);
      expect(
        conversation.messages.whereType<AnalysisMessage>().map((m) => m.id),
        ['msg-2', 'msg-6'],
      );
    });

    test('a malformed chat body becomes an unknown failure', () async {
      source.chatResponse = {'chat_id': '', 'messages': []};

      final result = await repository.fetchChat('chat-1');

      expect(
        result,
        const Result<ChatConversation>.failure(
          ChatFailure(ChatErrorCode.unknown),
        ),
      );
    });
  });

  group('savedChat', () {
    late FakeJsonCache cache;
    late ChatRepositoryImpl cachedRepository;

    Map<String, dynamic> storedAnalysis() => {
      'analysis_id': 'analysis-1',
      'chat_id': 'chat-1',
      'risk_level': 'danger',
      'contract_title': 'Residential Lease',
      'summary': 'One sided lease.',
      'flagged_clauses': <Object>[],
      'key_dates': <Object>[],
      'explanation_md': '## Summary',
    };

    Map<String, dynamic> savedChatJson({
      String? pendingJobId,
      bool withAnalysis = true,
    }) => {
      'chat_id': 'chat-1',
      'title': 'Residential Lease',
      'created_at': '2026-12-17T10:00:00Z',
      'messages': <dynamic>[
        {
          'message_id': 'msg-1',
          'role': 'user',
          'text': 'Review this',
          'file_count': 1,
          'created_at': '2026-12-17T10:00:00Z',
        },
        if (withAnalysis)
          {
            'message_id': 'msg-2',
            'role': 'assistant',
            'kind': 'analysis',
            'analysis_id': 'analysis-1',
            'created_at': '2026-12-17T10:01:00Z',
          },
      ],
      'pending_job_id': pendingJobId,
    };

    setUp(() {
      cache = FakeJsonCache();
      source.cache = cache;
      cachedRepository = ChatRepositoryImpl(
        source,
        const FailureMapper(),
        cache: cache,
      );
    });

    test('returns the saved conversation and its analyses', () async {
      cache.seed('chat_chat-1', 'chat', savedChatJson());
      cache.seed('chat_chat-1', 'analysis_analysis-1', storedAnalysis());

      final conversation = await cachedRepository.savedChat('chat-1');

      expect(conversation, isNotNull);
      expect(conversation!.chatId, 'chat-1');
      expect(conversation.title, 'Residential Lease');
      expect(conversation.pendingJobId, isNull);
      expect(conversation.pendingJobKind, isNull);
      expect(conversation.analysisFailed, isFalse);
      expect(conversation.messages, hasLength(2));
      final analysis = conversation.messages[1] as AnalysisMessage;
      expect(analysis.analysisId, 'analysis-1');
      expect(analysis.isComplete, isTrue);
      expect(analysis.draft.risk!.contractTitle, 'Residential Lease');
    });

    test('ignores a saved pending job id', () async {
      cache.seed(
        'chat_chat-1',
        'chat',
        savedChatJson(pendingJobId: 'job-1', withAnalysis: false),
      );

      final conversation = await cachedRepository.savedChat('chat-1');

      expect(conversation, isNotNull);
      expect(conversation!.pendingJobId, isNull);
      expect(conversation.pendingJobKind, isNull);
      expect(conversation.analysisFailed, isFalse);
      expect(conversation.messages, hasLength(1));
    });

    test('returns null when the chat copy is missing', () async {
      expect(await cachedRepository.savedChat('chat-1'), isNull);
    });

    test('returns null when any analysis copy is missing', () async {
      cache.seed('chat_chat-1', 'chat', savedChatJson());

      expect(await cachedRepository.savedChat('chat-1'), isNull);
    });

    test('returns null when the saved chat is unreadable', () async {
      cache.seed('chat_chat-1', 'chat', {
        'chat_id': '',
        'messages': <Object>[],
      });

      expect(await cachedRepository.savedChat('chat-1'), isNull);
    });

    test('returns null when signed out', () async {
      cache.seed('chat_chat-1', 'chat', savedChatJson(withAnalysis: false));
      cache.signedOut = true;

      expect(await cachedRepository.savedChat('chat-1'), isNull);
    });

    test('fetchChat opens the cache before the request', () async {
      source.chatResponse = savedChatJson(withAnalysis: false);
      source.analysisResponses['analysis-1'] = storedAnalysis();

      await cachedRepository.fetchChat('chat-1');

      expect(source.openCallsAtFetchChat, 1);
    });

    test('fetchChat deletes the cached group on 404', () async {
      cache.seed('chat_chat-1', 'chat', savedChatJson());
      source.chatError = const ServerException('missing', statusCode: 404);

      final result = await cachedRepository.fetchChat('chat-1');

      expect(
        result,
        const Result<ChatConversation>.failure(
          ChatFailure(ChatErrorCode.notFound),
        ),
      );
      expect(cache.raw('chat_chat-1', 'chat'), isNull);
      expect(cache.deletedGroups, contains('chat_chat-1'));
    });

    test('fetchChat keeps the cached group on other failures', () async {
      cache.seed('chat_chat-1', 'chat', savedChatJson());
      source.chatError = const NetworkException('offline');

      await cachedRepository.fetchChat('chat-1');

      expect(cache.raw('chat_chat-1', 'chat'), isNotNull);
      expect(cache.deletedGroups, isEmpty);
    });
  });

  group('exportPdf', () {
    test('returns the downloaded bytes and passes the analysis id', () async {
      final bytes = Uint8List.fromList([37, 80, 68, 70]);
      source.exportResponse = bytes;

      final result = await repository.exportPdf('analysis-1');

      expect(source.lastExportAnalysisId, 'analysis-1');
      expect(result, Result.success(bytes));
    });

    test('maps HTTP and network failures to chat codes', () async {
      final cases = <(Object, ChatErrorCode)>[
        (
          ServerException('limit', statusCode: 403),
          ChatErrorCode.planLimitReached,
        ),
        (ServerException('missing', statusCode: 404), ChatErrorCode.notFound),
        (NetworkException('offline'), ChatErrorCode.network),
        (StateError('unexpected'), ChatErrorCode.unknown),
      ];

      for (final (error, expectedCode) in cases) {
        source.exportError = error;
        final result = await repository.exportPdf('analysis-1');
        expect(
          result,
          Result<Uint8List>.failure(ChatFailure(expectedCode)),
          reason: '$error',
        );
      }
    });
  });
}
