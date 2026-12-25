import 'dart:typed_data';

import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_job.dart';

abstract interface class ChatRepository {
  /// `POST /v1/chats` (new chat) or `POST /v1/chats/{chat_id}/messages`.
  Future<Result<ChatJob>> sendMessage({
    required String? chatId,
    required String? text,
    required List<ChatAttachment> attachments,
  });

  /// `GET /v1/chats/{chat_id}` plus `GET /v1/analyses/{analysis_id}` for each
  /// stored analysis, mapped into the conversation to reopen.
  Future<Result<ChatConversation>> fetchChat(String chatId);

  /// The conversation saved in the offline cache, or null when the chat or
  /// any of its analyses is missing or unreadable. A saved `pending_job_id`
  /// is ignored.
  Future<ChatConversation?> savedChat(String chatId);

  /// `GET /v1/jobs/{job_id}/events`, parsed into typed events. Stream failures
  /// arrive as a [ChatErrorEvent] so the cubit handles one path.
  Stream<ChatEvent> jobEvents(String jobId);

  /// `GET /v1/analyses/{analysis_id}/pdf`; returns the flattened report bytes.
  Future<Result<Uint8List>> exportPdf(String analysisId);
}
