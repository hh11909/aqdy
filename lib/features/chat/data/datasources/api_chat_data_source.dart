import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/core/network/sse_reader.dart';
import 'package:aqdy/features/chat/data/datasources/attachment_file_reader.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/message_rules.dart';
import 'package:dio/dio.dart';

/// [ChatDataSource] on the real contract endpoints (`docs/api-contract.md`).
///
/// Uses the shared authenticated [Dio] so the core interceptor attaches the
/// Firebase token and retries on 401. Error responses are mapped to core
/// exceptions without logging contract text or file names.
class ApiChatDataSource implements ChatDataSource {
  ApiChatDataSource(
    this._dio,
    this._sse,
    this._mapper, {
    required this.languageCode,
    Future<Uint8List> Function(ChatAttachment attachment)? readAttachment,
  }) : _readAttachment = readAttachment ?? _readPickedAttachment;

  /// Uploads can be up to 20 MB; the 30 s default Dio send timeout is too short
  /// on slower connections.
  static const _sendTimeout = Duration(minutes: 5);

  final Dio _dio;
  final SseReader _sse;
  final DioExceptionMapper _mapper;
  final String Function() languageCode;
  final Future<Uint8List> Function(ChatAttachment attachment) _readAttachment;

  static Future<Uint8List> _readPickedAttachment(ChatAttachment attachment) =>
      const AttachmentFileReader().read(attachment);

  @override
  Future<Map<String, dynamic>> sendMessage({
    String? chatId,
    String? text,
    required List<ChatAttachment> attachments,
  }) async {
    final normalizedText = text?.trim();
    final hasText = normalizedText != null && normalizedText.isNotEmpty;
    if (!hasText && attachments.isEmpty) {
      throw const ServerException('Text or files required.', statusCode: 400);
    }
    if (chatId == null && attachments.isEmpty) {
      throw const ServerException(
        'A new chat must start with files.',
        statusCode: 400,
      );
    }
    if (normalizedText != null &&
        normalizedText.length > maxMessageTextLength) {
      throw const ServerException('The message is too long.', statusCode: 400);
    }
    if (attachments.any((file) => !isAllowedAttachment(file))) {
      throw const ServerException('Unsupported file type.', statusCode: 415);
    }
    if (attachments.length > maxAttachmentsPerMessage) {
      throw const ServerException(
        'Too many files were attached.',
        statusCode: 400,
      );
    }
    final totalBytes = attachments.fold<int>(
      0,
      (sum, file) => sum + file.sizeBytes,
    );
    if (totalBytes > maxTotalAttachmentBytes) {
      throw const ServerException('Files are too large.', statusCode: 413);
    }

    final form = FormData();
    if (hasText) {
      form.fields.add(MapEntry('text', normalizedText));
    }
    for (final attachment in attachments) {
      final bytes = await _readAttachment(attachment);
      form.files.add(
        MapEntry(
          'files',
          MultipartFile.fromBytes(
            bytes,
            filename: attachment.name,
            contentType: DioMediaType.parse(attachment.normalizedMimeType),
          ),
        ),
      );
    }

    final path = chatId == null
        ? '/v1/chats'
        : '/v1/chats/${Uri.encodeComponent(chatId)}/messages';
    try {
      final response = await _dio.post<String>(
        path,
        data: form,
        options: Options(
          responseType: ResponseType.plain,
          sendTimeout: _sendTimeout,
          headers: {'Accept-Language': languageCode()},
        ),
      );
      return _decodeObject(response.data);
    } on DioException catch (error) {
      throw _mapper.map(error);
    } on FormatException {
      throw const ServerException('The server returned an invalid response.');
    }
  }

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) =>
      _getObject('/v1/chats/${Uri.encodeComponent(chatId)}');

  @override
  Future<List<RecentChat>> fetchRecentChats({int limit = 20}) async {
    try {
      final response = await _dio.get<String>(
        '/v1/chats',
        queryParameters: {'limit': limit},
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept-Language': languageCode()},
        ),
      );
      return _decodeRecentChats(response.data);
    } on DioException catch (error) {
      throw _mapper.map(error);
    } on FormatException {
      throw const ServerException('The server returned an invalid response.');
    }
  }

  static List<RecentChat> _decodeRecentChats(String? body) {
    if (body == null || body.isEmpty) {
      throw const FormatException('Empty response.');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid response.');
    }
    final rawItems = decoded['items'];
    if (rawItems is! List) {
      throw const FormatException('Missing items.');
    }
    final chats = <RecentChat>[];
    for (final raw in rawItems) {
      if (raw is! Map) {
        throw const FormatException('Invalid item.');
      }
      final item = raw.cast<String, dynamic>();
      final chatId = item['chat_id'];
      final rawUpdatedAt = item['updated_at'];
      final updatedAt = rawUpdatedAt is String
          ? DateTime.tryParse(rawUpdatedAt)
          : null;
      if (chatId is! String || chatId.isEmpty || updatedAt == null) {
        throw const FormatException('Invalid item.');
      }
      chats.add(RecentChat(chatId: chatId, updatedAt: updatedAt));
    }
    return chats;
  }

  @override
  Future<Map<String, dynamic>> fetchAnalysis(
    String chatId,
    String analysisId,
  ) => _getObject('/v1/analyses/${Uri.encodeComponent(analysisId)}');

  Future<Map<String, dynamic>> _getObject(String path) async {
    try {
      final response = await _dio.get<String>(
        path,
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept-Language': languageCode()},
        ),
      );
      return _decodeObject(response.data);
    } on DioException catch (error) {
      throw _mapper.map(error);
    } on FormatException {
      throw const ServerException('The server returned an invalid response.');
    }
  }

  static Map<String, dynamic> _decodeObject(String? body) {
    if (body == null || body.isEmpty) {
      throw const ServerException('The server returned an invalid response.');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      throw const ServerException('The server returned an invalid response.');
    }
    return decoded;
  }

  @override
  Stream<SseEvent> jobEvents(String jobId) {
    late StreamController<SseEvent> controller;
    StreamSubscription<SseEvent>? subscription;
    controller = StreamController<SseEvent>(
      onListen: () {
        subscription = _sse
            .read(
              '/v1/jobs/${Uri.encodeComponent(jobId)}/events',
              onReconnect: () {
                if (!controller.isClosed) {
                  controller.add(
                    const SseEvent(
                      name: 'reconnect',
                      data: <String, dynamic>{},
                    ),
                  );
                }
              },
            )
            .listen(
              controller.add,
              onError: (Object error, StackTrace stackTrace) {
                if (!controller.isClosed) {
                  controller.addError(error, stackTrace);
                }
              },
              onDone: () {
                if (!controller.isClosed) {
                  controller.close();
                }
              },
            );
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<Uint8List> exportAnalysisPdf(String analysisId) async {
    try {
      final response = await _dio.get<Object?>(
        '/v1/analyses/${Uri.encodeComponent(analysisId)}/pdf',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {
            'Accept': 'application/pdf',
            'Accept-Language': languageCode(),
          },
        ),
      );
      final data = response.data;
      if (data is! List<int> || data.isEmpty) {
        throw const ServerException('The server returned an empty PDF.');
      }
      return data is Uint8List ? data : Uint8List.fromList(data);
    } on DioException catch (error) {
      throw _mapper.map(error);
    }
  }
}
