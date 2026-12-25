import 'dart:async';
import 'dart:typed_data';

import 'package:aqdy/core/error/exceptions.dart';
import 'package:aqdy/core/network/sse_event.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';

/// In-memory stand-in for the chat endpoints, used when no backend is
/// configured (preview and tests).
///
/// It behaves like the contract: the first message must carry files, every
/// accepted message starts a job, and the job stream replays schema-shaped
/// `risk`, `clause`, `key_dates`, `explanation` / `answer`, `done` events.
/// Chats and analyses are kept in memory so a finished chat can be reopened
/// through [fetchChat] and [fetchAnalysis].
/// The analysis content is a made-up lease used only for development.
class FakeChatDataSource implements ChatDataSource {
  FakeChatDataSource({this.eventDelay = const Duration(milliseconds: 120)});

  /// Pause before each event so the skeleton is visible in the preview.
  final Duration eventDelay;

  final _jobs = <String, _FakeJob>{};
  final _chats = <String, _FakeChat>{};
  final _analyses = <String>{};
  int _counter = 0;

  String _nextId(String prefix) => '$prefix-${++_counter}';

  String _stamp() => DateTime.now()
      .toUtc()
      .add(Duration(milliseconds: _counter))
      .toIso8601String();

  @override
  Future<Map<String, dynamic>> sendMessage({
    String? chatId,
    String? text,
    required List<ChatAttachment> attachments,
  }) async {
    final hasText = text != null && text.trim().isNotEmpty;
    if (!hasText && attachments.isEmpty) {
      throw const ServerException('Text or files required.', statusCode: 400);
    }
    if (chatId == null && attachments.isEmpty) {
      throw const ServerException(
        'A new chat must start with files.',
        statusCode: 400,
      );
    }
    if (attachments.any((file) => !isAllowedAttachment(file))) {
      throw const ServerException('Unsupported file type.', statusCode: 415);
    }
    if (attachments.length > maxAttachmentsPerMessage) {
      throw const ServerException(
        'At most $maxAttachmentsPerMessage files.',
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

    final kind = attachments.isNotEmpty ? 'analysis' : 'follow_up';
    final resolvedChatId = chatId ?? _nextId('chat');
    final chat = _chats.putIfAbsent(
      resolvedChatId,
      () => _FakeChat(id: resolvedChatId, createdAt: _stamp()),
    );
    chat.updatedAt = _stamp();
    final messageId = _nextId('message');
    final jobId = _nextId('job');
    final assistantMessageId = _nextId('assistant');
    final analysisId = kind == 'analysis' ? _nextId('analysis') : null;

    chat.messages.add({
      'message_id': messageId,
      'role': 'user',
      'text': hasText ? text : null,
      'file_count': attachments.length,
      'created_at': _stamp(),
    });

    final Map<String, dynamic> assistantMessage;
    final List<SseEvent> events;
    Map<String, dynamic>? analysisData;
    if (kind == 'analysis') {
      assistantMessage = {
        'message_id': assistantMessageId,
        'role': 'assistant',
        'kind': 'analysis',
        'analysis_id': analysisId,
        'created_at': _stamp(),
      };
      analysisData = _analysisData(
        chatId: resolvedChatId,
        analysisId: analysisId!,
        createdAt: _stamp(),
      );
      events = _analysisEvents(
        messageId: assistantMessageId,
        analysisId: analysisId,
      );
    } else {
      assistantMessage = {
        'message_id': assistantMessageId,
        'role': 'assistant',
        'kind': 'follow_up',
        'md': _answerChunks.join(),
        'created_at': _stamp(),
      };
      events = _followUpEvents(messageId: assistantMessageId);
    }

    _jobs[jobId] = _FakeJob(
      chatId: resolvedChatId,
      events: events,
      assistantMessage: assistantMessage,
      analysisId: analysisId,
      analysisData: analysisData,
    );
    chat.pendingJobId = jobId;

    return {
      'chat_id': resolvedChatId,
      'message_id': messageId,
      'job_id': jobId,
      'kind': kind,
    };
  }

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) async {
    final chat = _chats[chatId];
    if (chat == null) {
      throw const ServerException('Chat not found.', statusCode: 404);
    }
    return {
      'chat_id': chat.id,
      'title': chat.title,
      'created_at': chat.createdAt,
      'messages': [
        for (final message in chat.messages) Map<String, dynamic>.from(message),
      ],
      'pending_job_id': chat.pendingJobId,
    };
  }

  @override
  Future<List<RecentChat>> fetchRecentChats({int limit = 20}) async {
    final chats = _chats.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return [
      for (final chat in chats.take(limit))
        RecentChat(chatId: chat.id, updatedAt: DateTime.parse(chat.updatedAt)),
    ];
  }

  @override
  Future<Map<String, dynamic>> fetchAnalysis(
    String chatId,
    String analysisId,
  ) async {
    final chat = _chats[chatId];
    final analysis = chat?.analyses[analysisId];
    if (analysis != null) return Map<String, dynamic>.from(analysis);
    for (final chat in _chats.values) {
      final analysis = chat.analyses[analysisId];
      if (analysis != null) return Map<String, dynamic>.from(analysis);
    }
    throw const ServerException('Analysis not found.', statusCode: 404);
  }

  @override
  Stream<SseEvent> jobEvents(String jobId) async* {
    final job = _jobs[jobId];
    if (job == null) {
      yield const SseEvent(
        name: 'error',
        data: {'code': 'not_found', 'message': 'Job not found.'},
      );
      return;
    }
    for (final event in job.events) {
      if (eventDelay > Duration.zero) {
        await Future<void>.delayed(eventDelay);
      }
      // Store the result before yielding the terminal event: a listener that
      // stops reading at `done` cancels the stream and would never resume us.
      if (event.name == 'done') {
        _finishJob(jobId, job);
      } else if (event.name == 'error') {
        _abortJob(jobId, job);
      }
      yield event;
      if (event.name == 'done' || event.name == 'error') return;
    }
  }

  void _finishJob(String jobId, _FakeJob job) {
    if (job.finished) return;
    job.finished = true;
    final chat = _chats[job.chatId];
    if (chat == null) return;
    if (chat.pendingJobId == jobId) chat.pendingJobId = null;
    chat.updatedAt = _stamp();
    final assistant = job.assistantMessage;
    if (assistant != null) chat.messages.add(assistant);
    final analysisId = job.analysisId;
    final analysisData = job.analysisData;
    if (analysisId != null && analysisData != null) {
      _analyses.add(analysisId);
      chat.analyses[analysisId] = analysisData;
    }
  }

  void _abortJob(String jobId, _FakeJob job) {
    if (job.finished) return;
    job.finished = true;
    final chat = _chats[job.chatId];
    if (chat != null && chat.pendingJobId == jobId) {
      chat.pendingJobId = null;
      chat.updatedAt = _stamp();
    }
  }

  @override
  Future<Uint8List> exportAnalysisPdf(String analysisId) async {
    if (!_analyses.contains(analysisId)) {
      throw const ServerException('Analysis not found.', statusCode: 404);
    }
    return _buildPreviewPdf(analysisId);
  }

  /// A valid one-page, flattened PDF (no form fields or annotations) used only
  /// by the fake data source.
  static Uint8List _buildPreviewPdf(String analysisId) {
    final safeId = analysisId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
    final stream =
        'BT /F1 18 Tf 50 780 Td (Aqdy analysis report - preview) Tj '
        '0 -28 Td /F1 11 Tf (Analysis ID: $safeId) Tj ET';
    final objects = <String>[
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      '<< /Length ${stream.length} >>\nstream\n$stream\nendstream',
    ];
    final buffer = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(buffer.length);
      buffer
        ..write('${i + 1} 0 obj\n')
        ..write(objects[i])
        ..write('\nendobj\n');
    }
    final xrefOffset = buffer.length;
    buffer
      ..write('xref\n')
      ..write('0 ${objects.length + 1}\n')
      ..write('0000000000 65535 f \n');
    for (final offset in offsets) {
      buffer.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    buffer
      ..write('trailer\n')
      ..write('<< /Size ${objects.length + 1} /Root 1 0 R >>\n')
      ..write('startxref\n')
      ..write('$xrefOffset\n')
      ..write('%%EOF\n');
    return Uint8List.fromList(buffer.toString().codeUnits);
  }

  static const _riskData = <String, dynamic>{
    'contract_title': 'Residential Lease Agreement',
    'contract_type': 'rental',
    'contract_language': 'en',
    'user_side': 'tenant',
    'risk_level': 'danger',
    'summary':
        'The lease shifts most obligations and penalties to the tenant, '
        'with immediate eviction and an uncapped indemnity.',
    'parties': [
      {
        'role': 'Landlord',
        'description': 'Owns the apartment and receives the rent.',
      },
      {
        'role': 'Tenant',
        'description': 'Rents the apartment and pays the monthly rent.',
      },
    ],
    'party_balance': {
      'favors': 0,
      'reason':
          'Most duties, penalties and termination rights favor the landlord.',
    },
  };

  static const _clauses = <Map<String, dynamic>>[
    {
      'title': 'Immediate eviction and forfeiture',
      'quote':
          'The landlord may terminate the tenancy immediately on any late '
          'payment without notice and keep the full deposit.',
      'issue':
          'There is no cure period and the penalty is disproportionate to '
          'the delay.',
      'suggestion':
          'Termination requires written notice and a 30-day cure period; '
          'any retained amount must match proven losses.',
      'severity': 'high',
      'category': 'penalty',
    },
    {
      'title': 'Uncapped tenant indemnity',
      'quote':
          'The tenant shall compensate the landlord for any and all losses '
          'arising from the use of the apartment.',
      'issue':
          'The obligation has no cap and includes indirect or consequential '
          'losses.',
      'suggestion':
          'Cap the tenant liability at the annual rent, excluding indirect '
          'or consequential losses.',
      'severity': 'medium',
      'category': 'liability',
    },
  ];

  static const _keyDates = <Map<String, dynamic>>[
    {'label': 'Rent payment due', 'date': '2027-01-05', 'kind': 'payment'},
    {
      'label': 'Renewal notice deadline',
      'date': '2027-05-31',
      'kind': 'notice',
    },
    {'label': 'Lease renewal', 'date': '2027-06-30', 'kind': 'renewal'},
  ];

  static const _explanationChunks = <String>[
    '## What the contract says\n\n',
    'The lease **heavily favors the landlord**. The tenant carries most '
        'of the risk while the landlord keeps wide powers to end the '
        'tenancy.\n\n'
        '- Eviction can happen on the first late payment.\n'
        '- The deposit can be kept without showing actual losses.\n\n',
    '### What to negotiate\n\n'
        '1. Ask for a written notice period before termination.\n'
        '2. Add a **30-day cure period** for late payment.\n'
        '3. Cap the tenant liability at the annual rent.\n',
  ];

  static const _answerChunks = <String>[
    'The biggest risk is the **immediate eviction** clause.\n\n'
        '- Ask for a written notice period.\n'
        '- Negotiate a **30-day cure period** before termination.\n',
    '\nA deposit should only cover proven losses, so ask for an '
        'itemized statement before any deduction.\n',
  ];

  static Map<String, dynamic> _analysisData({
    required String chatId,
    required String analysisId,
    required String createdAt,
  }) => {
    'schema_version': 1,
    'prompt_version': 'analysis-1',
    ..._riskData,
    'flagged_clauses': [
      for (final clause in _clauses) Map<String, dynamic>.from(clause),
    ],
    'key_dates': [
      for (final date in _keyDates) Map<String, dynamic>.from(date),
    ],
    'explanation_md': _explanationChunks.join(),
    'analysis_id': analysisId,
    'chat_id': chatId,
    'created_at': createdAt,
  };

  List<SseEvent> _analysisEvents({
    required String messageId,
    required String analysisId,
  }) {
    return [
      const SseEvent(name: 'risk', data: _riskData),
      for (final clause in _clauses) SseEvent(name: 'clause', data: clause),
      const SseEvent(name: 'key_dates', data: {'key_dates': _keyDates}),
      for (final chunk in _explanationChunks)
        SseEvent(name: 'explanation', data: {'md': chunk}),
      SseEvent(
        name: 'done',
        data: {'analysis_id': analysisId, 'message_id': messageId},
      ),
    ];
  }

  List<SseEvent> _followUpEvents({required String messageId}) {
    return [
      for (final chunk in _answerChunks)
        SseEvent(name: 'answer', data: {'md': chunk}),
      SseEvent(name: 'done', data: {'message_id': messageId}),
    ];
  }
}

class _FakeChat {
  _FakeChat({required this.id, required this.createdAt})
    : updatedAt = createdAt;

  final String id;
  final String createdAt;
  String updatedAt;
  final String title = 'New Chat';
  final List<Map<String, dynamic>> messages = [];
  final Map<String, Map<String, dynamic>> analyses = {};
  String? pendingJobId;
}

class _FakeJob {
  _FakeJob({
    required this.chatId,
    required this.events,
    required this.assistantMessage,
    required this.analysisId,
    required this.analysisData,
  });

  final String chatId;
  final List<SseEvent> events;
  final Map<String, dynamic>? assistantMessage;
  final String? analysisId;
  final Map<String, dynamic>? analysisData;
  bool finished = false;
}
