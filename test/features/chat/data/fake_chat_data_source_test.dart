import 'dart:convert';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/features/chat/data/datasources/fake_chat_data_source.dart';
import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeChatDataSource source;

  setUp(() {
    source = FakeChatDataSource(eventDelay: Duration.zero);
  });

  test('a new chat must start with files', () async {
    expect(
      () => source.sendMessage(
        chatId: null,
        text: 'hello',
        attachments: const [],
      ),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'status', 400),
      ),
    );
  });

  test('a message needs text or files', () async {
    expect(
      () => source.sendMessage(
        chatId: 'chat-1',
        text: '   ',
        attachments: const [],
      ),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'status', 400),
      ),
    );
  });

  test('rejects unsupported and oversized files like the server', () async {
    expect(
      () => source.sendMessage(
        chatId: null,
        text: null,
        attachments: const [docxAttachment],
      ),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'status', 415),
      ),
    );
    expect(
      () => source.sendMessage(
        chatId: null,
        text: null,
        attachments: const [
          ChatAttachment(
            name: 'huge.pdf',
            mimeType: 'application/pdf',
            sizeBytes: maxTotalAttachmentBytes + 1,
          ),
        ],
      ),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'status', 413),
      ),
    );
  });

  test('an analysis job streams schema-shaped events in order', () async {
    final response = await source.sendMessage(
      chatId: null,
      text: 'Review this lease',
      attachments: const [pdfAttachment],
    );

    expect(response['chat_id'], isA<String>());
    expect(response['message_id'], isA<String>());
    expect(response['job_id'], isA<String>());
    expect(response['kind'], 'analysis');

    final events = await source
        .jobEvents(response['job_id'] as String)
        .toList();
    final names = events.map((event) => event.name).toList();
    expect(names.first, 'risk');
    expect(names, contains('clause'));
    expect(names, contains('key_dates'));
    expect(names, contains('explanation'));
    expect(names.last, 'done');

    final risk = events.first.data;
    expect(
      risk.keys,
      containsAll([
        'contract_title',
        'contract_type',
        'contract_language',
        'user_side',
        'risk_level',
        'summary',
        'parties',
        'party_balance',
      ]),
    );
    expect(risk['risk_level'], 'danger');
    expect(risk['parties'], isA<List>());
    expect(risk['party_balance'], isA<Map>());

    final clause = events.firstWhere((event) => event.name == 'clause').data;
    expect(
      clause.keys,
      containsAll([
        'title',
        'quote',
        'issue',
        'suggestion',
        'severity',
        'category',
      ]),
    );

    final done = events.last.data;
    expect(done['analysis_id'], isA<String>());
    expect(done['message_id'], isA<String>());
    expect(done['message_id'], isNot(response['message_id']));
  });

  test('a follow-up reuses the chat and streams answer events', () async {
    final first = await source.sendMessage(
      chatId: null,
      text: 'Review this',
      attachments: const [pdfAttachment],
    );
    final second = await source.sendMessage(
      chatId: first['chat_id'] as String,
      text: 'What about the deposit?',
      attachments: const [],
    );

    expect(second['chat_id'], first['chat_id']);
    expect(second['kind'], 'follow_up');

    final events = await source.jobEvents(second['job_id'] as String).toList();
    expect(events.map((event) => event.name), contains('answer'));
    expect(events.last.name, 'done');
    expect(events.last.data.containsKey('analysis_id'), isFalse);
  });

  test('an unknown job streams a not_found error', () async {
    final events = await source.jobEvents('missing').toList();
    expect(events, hasLength(1));
    expect(events.single.name, 'error');
    expect(events.single.data['code'], 'not_found');
  });

  test('exports a flattened read-only PDF for a created analysis', () async {
    final response = await source.sendMessage(
      chatId: null,
      text: 'Review this',
      attachments: const [pdfAttachment],
    );
    final events = await source
        .jobEvents(response['job_id'] as String)
        .toList();
    final analysisId = events.last.data['analysis_id'] as String;

    final bytes = await source.exportAnalysisPdf(analysisId);
    final text = latin1.decode(bytes);

    expect(text.startsWith('%PDF-'), isTrue);
    expect(text, contains('%%EOF'));
    expect(text, isNot(contains('/AcroForm')));
    expect(text, isNot(contains('/Annots')));
    expect(text, isNot(contains('/Widget')));
  });

  test('exporting an unknown analysis fails with not_found', () async {
    expect(
      () => source.exportAnalysisPdf('missing'),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'status', 404),
      ),
    );
  });

  test('rejects too many files', () async {
    final files = List.generate(
      maxAttachmentsPerMessage + 1,
      (i) => ChatAttachment(
        name: 'page_$i.jpg',
        mimeType: 'image/jpeg',
        sizeBytes: 1000,
      ),
    );
    expect(
      () => source.sendMessage(chatId: null, text: null, attachments: files),
      throwsA(
        isA<ServerException>()
            .having((e) => e.statusCode, 'status', 400)
            .having((e) => e.message, 'message', contains('10 files')),
      ),
    );
  });

  group('fetchChat and fetchAnalysis', () {
    test('a pending chat lists only the user message and the job id', () async {
      final sent = await source.sendMessage(
        chatId: null,
        text: 'Review this lease',
        attachments: const [pdfAttachment, imageAttachment],
      );
      final chatId = sent['chat_id'] as String;

      final chat = await source.fetchChat(chatId);

      expect(chat['chat_id'], chatId);
      expect(chat['title'], isA<String>());
      expect(chat['pending_job_id'], sent['job_id']);
      final messages = chat['messages'] as List;
      expect(messages, hasLength(1));
      expect(messages.single, containsPair('role', 'user'));
      expect(messages.single, containsPair('text', 'Review this lease'));
      expect(messages.single, containsPair('file_count', 2));
    });

    test('a finished analysis is listed with its analysis id', () async {
      final sent = await source.sendMessage(
        chatId: null,
        text: 'Review this lease',
        attachments: const [pdfAttachment],
      );
      final chatId = sent['chat_id'] as String;
      final jobId = sent['job_id'] as String;
      final done = (await source.jobEvents(jobId).toList()).last;
      final analysisId = done.data['analysis_id'] as String;

      final chat = await source.fetchChat(chatId);

      expect(chat['pending_job_id'], isNull);
      final messages = chat['messages'] as List;
      expect(messages, hasLength(2));
      expect(messages[1], containsPair('kind', 'analysis'));
      expect(messages[1], containsPair('analysis_id', analysisId));
      expect((messages[1] as Map).containsKey('md'), isFalse);

      final analysis = await source.fetchAnalysis(chatId, analysisId);
      expect(analysis['analysis_id'], analysisId);
      expect(analysis['chat_id'], chatId);
      expect(analysis['risk_level'], 'danger');
      expect(analysis['flagged_clauses'], isA<List>());
      expect(analysis['key_dates'], isA<List>());
      expect(analysis['explanation_md'], isA<String>());
    });

    test(
      'a listener that stops at done still finds the stored analysis',
      () async {
        final sent = await source.sendMessage(
          chatId: null,
          text: 'Review this lease',
          attachments: const [pdfAttachment],
        );
        final chatId = sent['chat_id'] as String;
        final jobId = sent['job_id'] as String;

        String? analysisId;
        await for (final event in source.jobEvents(jobId)) {
          if (event.name == 'done') {
            analysisId = event.data['analysis_id'] as String;
            break;
          }
        }

        final chat = await source.fetchChat(chatId);
        expect(chat['pending_job_id'], isNull);
        final messages = chat['messages'] as List;
        expect(messages, hasLength(2));
        expect(messages[1], containsPair('kind', 'analysis'));
        expect(messages[1], containsPair('analysis_id', analysisId));

        final analysis = await source.fetchAnalysis(chatId, analysisId!);
        expect(analysis['analysis_id'], analysisId);
        final bytes = await source.exportAnalysisPdf(analysisId);
        expect(latin1.decode(bytes).startsWith('%PDF-'), isTrue);
      },
    );

    test('a follow-up answer is stored as markdown', () async {
      final first = await source.sendMessage(
        chatId: null,
        text: 'Review this',
        attachments: const [pdfAttachment],
      );
      final chatId = first['chat_id'] as String;
      await source.jobEvents(first['job_id'] as String).toList();

      final second = await source.sendMessage(
        chatId: chatId,
        text: 'What about the deposit?',
        attachments: const [],
      );
      await source.jobEvents(second['job_id'] as String).toList();

      final chat = await source.fetchChat(chatId);
      final messages = chat['messages'] as List;
      expect(messages, hasLength(4));
      expect(messages[3], containsPair('kind', 'follow_up'));
      expect(messages[3], containsPair('role', 'assistant'));
      expect((messages[3] as Map)['md'], isA<String>());
      expect((messages[3] as Map)['md'], isNotEmpty);
      expect(chat['pending_job_id'], isNull);
    });

    test('unknown chat and analysis ids fail with not_found', () async {
      await expectLater(
        source.fetchChat('missing'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 404),
        ),
      );
      await expectLater(
        source.fetchAnalysis('missing', 'missing'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 404),
        ),
      );
    });

    test('lists recent chats newest first and respects the limit', () async {
      final first = await source.sendMessage(
        chatId: null,
        text: 'First',
        attachments: const [pdfAttachment],
      );
      await source.jobEvents(first['job_id'] as String).toList();
      final second = await source.sendMessage(
        chatId: null,
        text: 'Second',
        attachments: const [pdfAttachment],
      );
      await source.jobEvents(second['job_id'] as String).toList();

      final recent = await source.fetchRecentChats(limit: 1);

      expect(recent, hasLength(1));
      expect(recent.single.chatId, second['chat_id']);
    });
  });
}
