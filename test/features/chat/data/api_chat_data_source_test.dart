import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:aqdy/core/network/sse_reader.dart';
import 'package:aqdy/features/chat/data/datasources/api_chat_data_source.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late Dio dio;
  late _FakeHttpClientAdapter adapter;
  late Future<ResponseBody> Function(RequestOptions options) handler;
  late ApiChatDataSource source;

  const lease = ChatAttachment(
    name: 'lease.pdf',
    mimeType: 'application/pdf',
    sizeBytes: 4,
    sourceUri: 'file:///tmp/lease.pdf',
  );
  const photo = ChatAttachment(
    name: 'page.jpg',
    mimeType: 'image/jpeg',
    sizeBytes: 3,
    sourceUri: 'file:///tmp/page.jpg',
  );

  const created = {
    'chat_id': 'chat-1',
    'message_id': 'message-1',
    'job_id': 'job-1',
    'kind': 'analysis',
  };

  setUp(() {
    handler = (_) async => _jsonResponse(created, 202);
    adapter = _FakeHttpClientAdapter((options) => handler(options));
    dio = Dio(BaseOptions(baseUrl: 'https://aqdy.test'));
    dio.httpClientAdapter = adapter;
    source = ApiChatDataSource(
      dio,
      SseReader(dio, const DioExceptionMapper(), reconnectDelay: Duration.zero),
      const DioExceptionMapper(),
      languageCode: () => 'ar',
      readAttachment: (attachment) async =>
          Uint8List.fromList(attachment.isPdf ? [37, 80, 68, 70] : [1, 2, 3]),
    );
  });

  tearDown(() {
    dio.close();
  });

  group('sendMessage', () {
    test('starts a new chat with multipart text and files', () async {
      final json = await source.sendMessage(
        chatId: null,
        text: 'Review this lease',
        attachments: const [lease, photo],
      );

      expect(json, created);
      expect(adapter.requests, hasLength(1));
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/v1/chats');
      expect(_header(request, 'accept-language'), 'ar');
      expect(
        _header(request, 'content-type'),
        startsWith('multipart/form-data; boundary='),
      );

      final form = request.data as FormData;
      expect(form.fields.map((e) => (e.key, e.value)), [
        ('text', 'Review this lease'),
      ]);
      expect(form.files.map((e) => e.key), ['files', 'files']);
      expect(form.files.map((e) => e.value.filename), [
        'lease.pdf',
        'page.jpg',
      ]);
      expect(form.files.map((e) => e.value.contentType?.mimeType), [
        'application/pdf',
        'image/jpeg',
      ]);
      expect(form.files.map((e) => e.value.length), [4, 3]);

      final body = String.fromCharCodes(adapter.requestBodies.single);
      expect(body, contains('name="text"'));
      expect(body, contains('Review this lease'));
      expect(body, contains('filename="lease.pdf"'));
      expect(body, contains('%PDF'));
    });

    test('posts a text-only follow-up to the existing chat', () async {
      handler = (_) async => _jsonResponse({
        'chat_id': 'chat-1',
        'message_id': 'message-2',
        'job_id': 'job-2',
        'kind': 'follow_up',
      }, 202);

      final json = await source.sendMessage(
        chatId: 'chat-1',
        text: 'What should I negotiate?',
        attachments: const [],
      );

      expect(json['kind'], 'follow_up');
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/v1/chats/chat-1/messages');
      final form = request.data as FormData;
      expect(form.fields.map((e) => (e.key, e.value)), [
        ('text', 'What should I negotiate?'),
      ]);
      expect(form.files, isEmpty);
    });

    test('rejects invalid input before any request', () async {
      final cases = <(String?, String?, List<ChatAttachment>, int)>[
        (null, 'hello', const [], 400),
        ('chat-1', '   ', const [], 400),
        (null, 'x' * 4001, const [lease], 400),
        (null, null, const [docxAttachment], 415),
        (
          null,
          null,
          const [
            ChatAttachment(
              name: 'huge.pdf',
              mimeType: 'application/pdf',
              sizeBytes: 1,
            ),
            ChatAttachment(
              name: 'huge2.pdf',
              mimeType: 'application/pdf',
              sizeBytes: 20 * 1024 * 1024,
            ),
          ],
          413,
        ),
        (
          null,
          null,
          [
            for (var i = 0; i < 11; i++)
              ChatAttachment(
                name: 'file$i.pdf',
                mimeType: 'application/pdf',
                sizeBytes: 1,
              ),
          ],
          400,
        ),
      ];

      for (final (chatId, text, attachments, status) in cases) {
        await expectLater(
          source.sendMessage(
            chatId: chatId,
            text: text,
            attachments: attachments,
          ),
          throwsA(
            isA<ServerException>().having(
              (e) => e.statusCode,
              'status',
              status,
            ),
          ),
          reason: '$chatId $text ${attachments.map((a) => a.name)}',
        );
      }
      expect(adapter.requests, isEmpty);
    });

    test('allows a long upload by overriding the send timeout', () async {
      await source.sendMessage(
        chatId: null,
        text: null,
        attachments: const [lease],
      );

      final request = adapter.requests.single;
      expect(request.sendTimeout, const Duration(minutes: 5));
      expect(request.sendTimeout, greaterThan(const Duration(seconds: 30)));
    });

    test('maps HTTP errors and network failures to core exceptions', () async {
      handler = (_) async => _jsonResponse({
        'error': {'code': 'plan_limit_reached', 'message': 'x'},
      }, 403);

      await expectLater(
        source.sendMessage(
          chatId: null,
          text: null,
          attachments: const [lease],
        ),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 403),
        ),
      );

      handler = (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
      await expectLater(
        source.sendMessage(chatId: 'chat-1', text: 'hi', attachments: const []),
        throwsA(isA<NetworkException>()),
      );
    });

    test('rejects a malformed response body', () async {
      handler = (_) async => ResponseBody.fromString(
        'not-json',
        202,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

      await expectLater(
        source.sendMessage(chatId: 'chat-1', text: 'hi', attachments: const []),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('jobEvents', () {
    test('reads the job SSE endpoint through the core reader', () async {
      handler = (_) async => ResponseBody.fromString(
        'event: answer\ndata: {"md":"Hello"}\n\n'
        'event: done\ndata: {"message_id":"message-1"}\n\n',
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream'],
        },
      );

      final events = await source.jobEvents('job-1').toList();

      expect(events.map((event) => event.name), ['answer', 'done']);
      expect(events.first.data, {'md': 'Hello'});
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/v1/jobs/job-1/events');
      expect(request.responseType, ResponseType.stream);
    });

    test('emits a reconnect marker before replayed events', () async {
      var call = 0;
      handler = (_) async {
        call++;
        if (call == 1) {
          return ResponseBody.fromString(
            'event: answer\ndata: {"md":"Hello "}\n\n',
            200,
            headers: {
              Headers.contentTypeHeader: ['text/event-stream'],
            },
          );
        }
        return ResponseBody.fromString(
          'event: answer\ndata: {"md":"Hello "}\n\n'
          'event: done\ndata: {"message_id":"message-1"}\n\n',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/event-stream'],
          },
        );
      };

      final events = await source.jobEvents('job-1').toList();

      expect(events.map((event) => event.name), [
        'answer',
        'reconnect',
        'answer',
        'done',
      ]);
      expect(adapter.requests, hasLength(2));
    });

    test('emits a ServerException from the reader on HTTP errors', () async {
      handler = (_) async => _jsonResponse({
        'error': {'code': 'not_found', 'message': 'x'},
      }, 404);

      await expectLater(
        source.jobEvents('missing').toList(),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 404),
        ),
      );
    });
  });

  group('fetchChat and fetchAnalysis', () {
    test('gets the chat with the contract path and language header', () async {
      const chat = {
        'chat_id': 'chat-1',
        'title': 'Lease',
        'created_at': '2026-12-17T10:00:00Z',
        'messages': <Object>[],
        'pending_job_id': null,
      };
      handler = (_) async => _jsonResponse(chat);

      final json = await source.fetchChat('chat 1');

      expect(json, chat);
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/v1/chats/chat%201');
      expect(request.responseType, ResponseType.plain);
      expect(_header(request, 'accept-language'), 'ar');
    });

    test('gets a stored analysis by id', () async {
      const analysis = {
        'analysis_id': 'analysis-1',
        'chat_id': 'chat-1',
        'risk_level': 'danger',
      };
      handler = (_) async => _jsonResponse(analysis);

      final json = await source.fetchAnalysis('chat-1', 'analysis-1');

      expect(json, analysis);
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/v1/analyses/analysis-1');
      expect(_header(request, 'accept-language'), 'ar');
    });

    test('gets the recent chats list with the limit query', () async {
      handler = (_) async => _jsonResponse({
        'items': [
          {
            'chat_id': 'chat-1',
            'title': 'Lease',
            'risk_level': 'danger',
            'contract_type': 'rental',
            'updated_at': '2026-12-17T10:00:00Z',
          },
          {
            'chat_id': 'chat-2',
            'title': null,
            'risk_level': null,
            'contract_type': null,
            'updated_at': '2026-12-18T10:00:00Z',
          },
        ],
        'next_cursor': null,
      });

      final chats = await source.fetchRecentChats(limit: 20);

      expect(chats.map((chat) => chat.chatId), ['chat-1', 'chat-2']);
      expect(chats.first.updatedAt, DateTime.utc(2026, 12, 17, 10));
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/v1/chats');
      expect(request.queryParameters, {'limit': 20});
      expect(_header(request, 'accept-language'), 'ar');
    });

    test('rejects malformed recent chats responses', () async {
      handler = (_) async => _jsonResponse({'items': 'nope'});
      await expectLater(
        source.fetchRecentChats(),
        throwsA(isA<ServerException>()),
      );

      handler = (_) async => _jsonResponse({
        'items': [
          {'chat_id': '', 'updated_at': '2026-12-17T10:00:00Z'},
        ],
      });
      await expectLater(
        source.fetchRecentChats(),
        throwsA(isA<ServerException>()),
      );

      handler = (_) async => _jsonResponse({
        'items': [
          {'chat_id': 'chat-1', 'updated_at': 'not-a-date'},
        ],
      });
      await expectLater(
        source.fetchRecentChats(),
        throwsA(isA<ServerException>()),
      );
    });

    test('maps recent chats HTTP errors and network failures', () async {
      handler = (_) async => _jsonResponse({
        'error': {'code': 'unauthorized', 'message': 'x'},
      }, 401);
      await expectLater(
        source.fetchRecentChats(),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 401),
        ),
      );

      handler = (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
      await expectLater(
        source.fetchRecentChats(),
        throwsA(isA<NetworkException>()),
      );
    });

    test('maps HTTP errors and network failures to core exceptions', () async {
      handler = (_) async => _jsonResponse({
        'error': {'code': 'not_found', 'message': 'x'},
      }, 404);

      await expectLater(
        source.fetchChat('missing'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 404),
        ),
      );
      await expectLater(
        source.fetchAnalysis('chat-1', 'missing'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 404),
        ),
      );

      handler = (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
      await expectLater(
        source.fetchChat('chat-1'),
        throwsA(isA<NetworkException>()),
      );
    });

    test('rejects malformed response bodies', () async {
      handler = (_) async => ResponseBody.fromString(
        'not-json',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

      await expectLater(
        source.fetchChat('chat-1'),
        throwsA(isA<ServerException>()),
      );
      await expectLater(
        source.fetchAnalysis('chat-1', 'analysis-1'),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('exportAnalysisPdf', () {
    test('downloads PDF bytes with the contract headers', () async {
      handler = (_) async => _bytesResponse([37, 80, 68, 70]);

      final bytes = await source.exportAnalysisPdf('analysis-1');

      expect(bytes, Uint8List.fromList([37, 80, 68, 70]));
      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/v1/analyses/analysis-1/pdf');
      expect(request.responseType, ResponseType.bytes);
      expect(_header(request, 'accept'), 'application/pdf');
      expect(_header(request, 'accept-language'), 'ar');
    });

    test('maps a plan limit 403 to a ServerException', () async {
      handler = (_) async => _jsonResponse({
        'error': {'code': 'plan_limit_reached', 'message': 'x'},
      }, 403);

      await expectLater(
        source.exportAnalysisPdf('analysis-1'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 403),
        ),
      );
    });

    test('rejects an empty PDF body', () async {
      handler = (_) async => _bytesResponse(const []);

      await expectLater(
        source.exportAnalysisPdf('analysis-1'),
        throwsA(isA<ServerException>()),
      );
    });
  });
}

ResponseBody _jsonResponse(Object? data, [int statusCode = 200]) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ResponseBody _bytesResponse(List<int> bytes, [int statusCode = 200]) {
  return ResponseBody.fromBytes(
    bytes,
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/pdf'],
    },
  );
}

String? _header(RequestOptions options, String name) {
  for (final entry in options.headers.entries) {
    if (entry.key.toLowerCase() == name) {
      return entry.value?.toString();
    }
  }
  return null;
}

final class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = [];
  final List<List<int>> requestBodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        body.addAll(chunk);
      }
    }
    requestBodies.add(body);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}
