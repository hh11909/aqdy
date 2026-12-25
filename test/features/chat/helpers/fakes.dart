import 'dart:async';
import 'dart:typed_data';

import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_job.dart';
import 'package:aqdy/features/chat/domain/repositories/chat_repository.dart';
import 'package:aqdy/features/chat/domain/repositories/pdf_file_saver.dart';

const pdfAttachment = ChatAttachment(
  name: 'lease.pdf',
  mimeType: 'application/pdf',
  sizeBytes: 1_200_000,
);

const imageAttachment = ChatAttachment(
  name: 'page.jpg',
  mimeType: 'image/jpeg',
  sizeBytes: 800_000,
);

const docxAttachment = ChatAttachment(
  name: 'notes.docx',
  mimeType:
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  sizeBytes: 20_000,
);

const analysisJob = ChatJob(
  chatId: 'chat-1',
  messageId: 'assistant-1',
  jobId: 'job-1',
  kind: ChatJobKind.analysis,
);

const followUpJob = ChatJob(
  chatId: 'chat-1',
  messageId: 'assistant-2',
  jobId: 'job-2',
  kind: ChatJobKind.followUp,
);

/// Records sends and answers with queued results and prepared event streams.
/// Test double for the device file picker: returns [next] and counts calls.
class FakeAttachmentPicker implements AttachmentPicker {
  List<ChatAttachment> next = const [];
  int calls = 0;
  int clearCalls = 0;
  final sources = <AttachmentSource>[];
  Object? error;

  @override
  Future<List<ChatAttachment>> pickAttachments({
    AttachmentSource source = AttachmentSource.device,
  }) async {
    calls++;
    sources.add(source);
    final failure = error;
    if (failure != null) throw failure;
    return next;
  }

  @override
  Future<void> clearTemporaryFiles() async {
    clearCalls++;
  }
}

class FakeChatRepository implements ChatRepository {
  final sendResults = <Result<ChatJob>>[];
  final exportResults = <Result<Uint8List>>[];
  final fetchResults = <Result<ChatConversation>>[];
  final streams = <String, Stream<ChatEvent>>{};
  final calls = <Map<String, Object?>>[];
  final exportCalls = <String>[];
  final fetchCalls = <String>[];
  final savedChats = <String, ChatConversation?>{};
  final savedCalls = <String>[];
  Completer<Result<ChatConversation>>? pendingFetch;

  @override
  Future<Result<ChatConversation>> fetchChat(String chatId) async {
    fetchCalls.add(chatId);
    final pending = pendingFetch;
    if (pending != null) return pending.future;
    return fetchResults.removeAt(0);
  }

  @override
  Future<ChatConversation?> savedChat(String chatId) async {
    savedCalls.add(chatId);
    return savedChats[chatId];
  }

  @override
  Future<Result<ChatJob>> sendMessage({
    required String? chatId,
    required String? text,
    required List<ChatAttachment> attachments,
  }) async {
    calls.add({'chatId': chatId, 'text': text, 'attachments': attachments});
    return sendResults.removeAt(0);
  }

  @override
  Stream<ChatEvent> jobEvents(String jobId) =>
      streams[jobId] ?? const Stream<ChatEvent>.empty();

  @override
  Future<Result<Uint8List>> exportPdf(String analysisId) async {
    exportCalls.add(analysisId);
    return exportResults.removeAt(0);
  }
}

/// Test double for the platform save dialog.
class FakePdfFileSaver implements PdfFileSaver {
  bool result = true;
  Object? error;
  Completer<bool>? pending;
  final calls = <({String fileName, Uint8List bytes})>[];

  @override
  Future<bool> savePdf({
    required String fileName,
    required Uint8List bytes,
  }) async {
    calls.add((fileName: fileName, bytes: bytes));
    final waiting = pending;
    if (waiting != null) return waiting.future;
    if (error != null) throw error!;
    return result;
  }
}
