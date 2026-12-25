import 'dart:async';
import 'dart:typed_data';

import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_job.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

final _now = DateTime(2026, 12, 18, 10, 42);

const _risk = AnalysisRisk(
  contractTitle: 'Lease',
  riskLevel: RiskLevel.danger,
  summary: 'One sided.',
  parties: [
    Party(role: 'Landlord', description: 'Owns the flat.'),
    Party(role: 'Tenant', description: 'Rents the flat.'),
  ],
  partyBalance: PartyBalance(favoredIndex: 0, reason: 'Favors landlord.'),
);

const _clause = FlaggedClause(
  title: 'Eviction',
  quote: 'Immediate eviction.',
  issue: 'No notice.',
  suggestion: 'Add notice.',
  severity: ClauseSeverity.high,
  category: ClauseCategory.termination,
);

void main() {
  late FakeChatRepository repository;
  late FakePdfFileSaver saver;
  late ChatCubit cubit;

  setUp(() {
    repository = FakeChatRepository();
    saver = FakePdfFileSaver();
    cubit = ChatCubit(repository, saver, now: () => _now);
  });

  tearDown(() => cubit.close());

  group('attachments', () {
    test('valid files are queued and can be removed', () {
      cubit.attach(const [pdfAttachment, imageAttachment]);
      expect(cubit.state.pendingAttachments, const [
        pdfAttachment,
        imageAttachment,
      ]);

      cubit.removeAttachment(pdfAttachment);
      expect(cubit.state.pendingAttachments, const [imageAttachment]);
    });

    test('an unsupported file is rejected and nothing is added', () {
      cubit.attach(const [pdfAttachment, docxAttachment]);
      expect(cubit.state.pendingAttachments, isEmpty);
      expect(cubit.state.composerIssue, ComposerIssue.unsupportedAttachment);
    });

    test('too many files are rejected', () {
      for (var i = 0; i < 10; i++) {
        cubit.attach([
          ChatAttachment(
            name: 'page_$i.jpg',
            mimeType: 'image/jpeg',
            sizeBytes: 100,
          ),
        ]);
      }
      expect(cubit.state.pendingAttachments, hasLength(10));

      cubit.attach(const [
        ChatAttachment(
          name: 'extra.jpg',
          mimeType: 'image/jpeg',
          sizeBytes: 100,
        ),
      ]);
      expect(cubit.state.pendingAttachments, hasLength(10));
      expect(cubit.state.composerIssue, ComposerIssue.tooManyAttachments);
    });

    test('too large files are rejected', () {
      cubit.attach(const [
        ChatAttachment(
          name: 'huge.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 21 * 1024 * 1024,
        ),
      ]);
      expect(cubit.state.pendingAttachments, isEmpty);
      expect(cubit.state.composerIssue, ComposerIssue.tooLargeAttachment);
    });
  });

  group('send', () {
    test('empty message is ignored', () async {
      await cubit.send(text: '   ');
      expect(repository.calls, isEmpty);
      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a new chat needs a contract file', () async {
      await cubit.send(text: 'Check this');

      expect(repository.calls, isEmpty);
      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.composerIssue, ComposerIssue.contractRequired);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a message over 4000 characters is rejected with a hint', () async {
      cubit.attach(const [pdfAttachment]);

      await cubit.send(text: 'a' * 4001);

      expect(repository.calls, isEmpty);
      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.composerIssue, ComposerIssue.messageTooLong);
      expect(cubit.state.pendingAttachments, const [pdfAttachment]);
      expect(cubit.state.isBusy, isFalse);
    });

    test(
      'a failed send removes the message and restores files and text',
      () async {
        repository.sendResults.add(
          const Result.failure(ChatFailure(ChatErrorCode.planLimitReached)),
        );
        cubit.attach(const [pdfAttachment]);

        await cubit.send(text: ' Check this ');

        expect(repository.calls.single['chatId'], isNull);
        expect(repository.calls.single['text'], 'Check this');
        expect(cubit.state.chatId, isNull);
        expect(cubit.state.isBusy, isFalse);
        expect(cubit.state.messages, isEmpty);
        expect(cubit.state.pendingAttachments, const [pdfAttachment]);
        expect(cubit.state.failedSendText, 'Check this');
        expect(cubit.state.errorCode, ChatErrorCode.planLimitReached);
      },
    );

    test('resending after a failed send adds the message once', () async {
      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Check this');
      expect(cubit.state.messages, isEmpty);

      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);
      await cubit.send(text: 'Check this');

      expect(repository.calls, hasLength(2));
      final userMessages = cubit.state.messages.whereType<UserMessage>();
      expect(userMessages, hasLength(1));
      expect(userMessages.single.text, 'Check this');
      expect(cubit.state.failedSendText, isNull);
    });

    test('a text-only follow-up in a reopened chat with a failed analysis is '
        'blocked with a hint', () async {
      repository.fetchResults.add(
        Result.success(
          ChatConversation(
            chatId: 'chat-1',
            title: 'Residential Lease',
            messages: [
              UserMessage(
                id: 'msg-1',
                createdAt: _now,
                text: 'Review this lease',
                fileCount: 1,
              ),
            ],
            analysisFailed: true,
          ),
        ),
      );
      await cubit.openChat('chat-1');

      await cubit.send(text: 'What about the deposit?');

      expect(repository.calls, isEmpty);
      expect(cubit.state.messages, hasLength(1));
      expect(cubit.state.composerIssue, ComposerIssue.analysisContractRequired);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a follow-up after a live analysis failure is blocked', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatErrorEvent(ChatErrorCode.aiFailed),
      ]);
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Review this');
      expect(cubit.state.chatId, 'chat-1');
      expect(cubit.state.errorCode, ChatErrorCode.aiFailed);

      // The picked file is kept for retry; without it a text-only follow-up
      // is still blocked.
      expect(cubit.state.pendingAttachments, const [pdfAttachment]);
      cubit.removeAttachment(pdfAttachment);
      await cubit.send(text: 'What about the deposit?');

      expect(repository.calls, hasLength(1));
      expect(cubit.state.messages, hasLength(1));
      expect(cubit.state.composerIssue, ComposerIssue.analysisContractRequired);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a failed analysis keeps files and text for retry and clears only '
        'on success', () async {
      var releases = 0;
      final retryCubit = ChatCubit(
        repository,
        saver,
        now: () => _now,
        releaseTemporaryFiles: () async => releases++,
      );
      addTearDown(retryCubit.close);
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      retryCubit.attach(const [pdfAttachment]);

      final sending = retryCubit.send(text: 'Review this');
      await pumpEventQueue();
      controller.add(const ChatErrorEvent(ChatErrorCode.aiFailed));
      await pumpEventQueue();
      await sending;

      expect(retryCubit.state.pendingAttachments, const [pdfAttachment]);
      expect(retryCubit.state.failedSendText, 'Review this');
      expect(retryCubit.state.errorCode, ChatErrorCode.aiFailed);
      expect(releases, 0);

      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);

      await retryCubit.retry();

      expect(repository.calls, hasLength(2));
      expect(repository.calls.last['attachments'], const [pdfAttachment]);
      expect(repository.calls.last['text'], 'Review this');
      expect(retryCubit.state.pendingAttachments, isEmpty);
      expect(retryCubit.state.failedSendText, isNull);
      expect(retryCubit.state.errorCode, isNull);
      expect(retryCubit.state.messages.whereType<UserMessage>(), hasLength(1));
      expect(releases, 1);
    });

    test('retry after a failed send resends the kept files and text', () async {
      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Check this');
      expect(cubit.state.pendingAttachments, const [pdfAttachment]);

      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);

      await cubit.retry();

      expect(repository.calls, hasLength(2));
      expect(repository.calls.last['attachments'], const [pdfAttachment]);
      expect(repository.calls.last['text'], 'Check this');
      expect(cubit.state.pendingAttachments, isEmpty);
      expect(cubit.state.failedSendText, isNull);
      expect(cubit.state.errorCode, isNull);
    });

    test('a successful send clears temp files once', () async {
      var releases = 0;
      final tracked = ChatCubit(
        repository,
        saver,
        now: () => _now,
        releaseTemporaryFiles: () async => releases++,
      );
      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);
      tracked.attach(const [pdfAttachment]);

      try {
        await tracked.send(text: 'Review this');
        expect(releases, 1);
      } finally {
        await tracked.close();
      }
      expect(releases, 1);
    });

    test('closing a chat with kept failed files clears temp files', () async {
      var releases = 0;
      final tracked = ChatCubit(
        repository,
        saver,
        now: () => _now,
        releaseTemporaryFiles: () async => releases++,
      );
      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatErrorEvent(ChatErrorCode.aiFailed),
      ]);
      tracked.attach(const [pdfAttachment]);

      await tracked.send(text: 'Review this');
      expect(tracked.state.pendingAttachments, const [pdfAttachment]);
      expect(releases, 0);

      await tracked.close();
      expect(releases, 1);
    });

    test(
      'attaching a contract in a failed chat clears the hint and starts a new '
      'analysis',
      () async {
        repository.fetchResults.add(
          Result.success(
            ChatConversation(
              chatId: 'chat-1',
              title: 'Residential Lease',
              messages: [
                UserMessage(
                  id: 'msg-1',
                  createdAt: _now,
                  text: 'Review this lease',
                  fileCount: 1,
                ),
              ],
              analysisFailed: true,
            ),
          ),
        );
        await cubit.openChat('chat-1');
        await cubit.send(text: 'Try again');
        expect(
          cubit.state.composerIssue,
          ComposerIssue.analysisContractRequired,
        );

        cubit.attach(const [pdfAttachment]);
        expect(cubit.state.composerIssue, isNull);
        repository.sendResults.add(const Result.success(analysisJob));
        repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
          ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
        ]);

        await cubit.send(text: 'Try again');

        expect(repository.calls.single['chatId'], 'chat-1');
        expect(repository.calls.single['attachments'], const [pdfAttachment]);
        final analysis = cubit.state.messages
            .whereType<AnalysisMessage>()
            .single;
        expect(analysis.analysisId, 'analysis-1');
        expect(analysis.isComplete, isTrue);
      },
    );

    test('a successful send clears any restored failed text', () async {
      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Check this');
      expect(cubit.state.failedSendText, 'Check this');

      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);
      await cubit.send(text: 'Check this');

      expect(cubit.state.failedSendText, isNull);
      expect(cubit.state.pendingAttachments, isEmpty);
    });

    test('streams an analysis into a complete message', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      cubit.attach(const [pdfAttachment]);

      final sending = cubit.send(text: 'Review this');
      await pumpEventQueue();

      expect(repository.calls.single['attachments'], const [pdfAttachment]);
      expect(cubit.state.isBusy, isTrue);
      expect(cubit.state.chatId, 'chat-1');
      expect(cubit.state.messages, hasLength(2));
      expect(cubit.state.messages.first, isA<UserMessage>());
      var assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.draft.risk, isNull);
      expect(assistant.isComplete, isFalse);

      controller.add(const ChatRiskEvent(_risk));
      await pumpEventQueue();
      assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.draft.risk, _risk);
      expect(cubit.state.title, 'Lease');

      controller.add(const ChatClauseEvent(_clause));
      controller.add(const ChatKeyDatesEvent([]));
      await pumpEventQueue();
      assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.draft.clauses, const [_clause]);
      expect(assistant.draft.keyDates, const []);
      expect(assistant.draft.clausesComplete, isTrue);

      controller.add(const ChatExplanationEvent('First '));
      controller.add(const ChatExplanationEvent('second.'));
      await pumpEventQueue();
      assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.draft.explanationMd, 'First second.');

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await pumpEventQueue();
      await sending;

      assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.isComplete, isTrue);
      expect(assistant.analysisId, 'analysis-1');
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.errorCode, isNull);
    });

    test('streams follow-up answers into a complete bubble', () async {
      // First message opens the chat with an analysis.
      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Review this');
      expect(cubit.state.chatId, 'chat-1');

      repository.sendResults.add(const Result.success(followUpJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[followUpJob.jobId] = controller.stream;

      final sending = cubit.send(text: 'What about the deposit?');
      await pumpEventQueue();

      expect(repository.calls.last['chatId'], 'chat-1');
      expect(repository.calls.last['attachments'], const []);
      expect(cubit.state.messages.last, isA<FollowUpMessage>());
      expect(cubit.state.isBusy, isTrue);

      controller.add(const ChatAnswerEvent('First '));
      controller.add(const ChatAnswerEvent('answer.'));
      await pumpEventQueue();
      var answer = cubit.state.messages.last as FollowUpMessage;
      expect(answer.markdown, 'First answer.');
      expect(answer.isComplete, isFalse);

      controller.add(const ChatDoneEvent(messageId: 'assistant-2'));
      await pumpEventQueue();
      await sending;

      answer = cubit.state.messages.last as FollowUpMessage;
      expect(answer.isComplete, isTrue);
      expect(cubit.state.isBusy, isFalse);
    });

    test(
      'a replayed risk resets the analysis draft instead of duplicating',
      () async {
        repository.sendResults.add(const Result.success(analysisJob));
        final controller = StreamController<ChatEvent>();
        addTearDown(controller.close);
        repository.streams[analysisJob.jobId] = controller.stream;
        cubit.attach(const [pdfAttachment]);

        final sending = cubit.send(text: 'Review this');
        await pumpEventQueue();
        controller.add(const ChatRiskEvent(_risk));
        controller.add(const ChatClauseEvent(_clause));
        controller.add(const ChatKeyDatesEvent([]));
        controller.add(const ChatExplanationEvent('First '));
        await pumpEventQueue();
        controller.add(const ChatRiskEvent(_risk));
        controller.add(const ChatClauseEvent(_clause));
        controller.add(const ChatKeyDatesEvent([]));
        controller.add(const ChatExplanationEvent('First '));
        controller.add(const ChatExplanationEvent('second.'));
        controller.add(
          const ChatDoneEvent(
            analysisId: 'analysis-1',
            messageId: 'assistant-1',
          ),
        );
        await pumpEventQueue();
        await sending;

        final assistant = cubit.state.messages.last as AnalysisMessage;
        expect(assistant.draft.risk, _risk);
        expect(assistant.draft.clauses, const [_clause]);
        expect(assistant.draft.keyDates, const []);
        expect(assistant.draft.explanationMd, 'First second.');
        expect(assistant.isComplete, isTrue);
        expect(cubit.state.isBusy, isFalse);
      },
    );

    test('a reconnect resets a follow-up answer before the replay', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Review this');

      repository.sendResults.add(const Result.success(followUpJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[followUpJob.jobId] = controller.stream;
      final sending = cubit.send(text: 'What about the deposit?');
      await pumpEventQueue();
      controller.add(const ChatAnswerEvent('Hello '));
      await pumpEventQueue();
      controller.add(const ChatReconnectEvent());
      controller.add(const ChatAnswerEvent('Hello '));
      controller.add(const ChatAnswerEvent('world'));
      controller.add(const ChatDoneEvent(messageId: 'assistant-2'));
      await pumpEventQueue();
      await sending;

      final answer = cubit.state.messages.last as FollowUpMessage;
      expect(answer.markdown, 'Hello world');
      expect(answer.isComplete, isTrue);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a reconnect mid-analysis resets the draft for the replay', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      cubit.attach(const [pdfAttachment]);

      final sending = cubit.send(text: 'Review this');
      await pumpEventQueue();
      controller.add(const ChatRiskEvent(_risk));
      controller.add(const ChatClauseEvent(_clause));
      await pumpEventQueue();
      controller.add(const ChatReconnectEvent());
      await pumpEventQueue();
      var assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.draft.risk, isNull);
      expect(assistant.draft.clauses, isEmpty);

      controller.add(const ChatRiskEvent(_risk));
      controller.add(const ChatClauseEvent(_clause));
      controller.add(const ChatKeyDatesEvent([]));
      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await pumpEventQueue();
      await sending;

      assistant = cubit.state.messages.last as AnalysisMessage;
      expect(assistant.draft.clauses, const [_clause]);
      expect(assistant.isComplete, isTrue);
    });

    test('a job error removes the partial answer and sets the code', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      cubit.attach(const [pdfAttachment]);

      final sending = cubit.send(text: 'Review this');
      await pumpEventQueue();
      controller.add(const ChatRiskEvent(_risk));
      controller.add(const ChatErrorEvent(ChatErrorCode.aiFailed));
      await pumpEventQueue();
      await sending;

      expect(cubit.state.messages, hasLength(1));
      expect(cubit.state.messages.single, isA<UserMessage>());
      expect(cubit.state.errorCode, ChatErrorCode.aiFailed);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a quota error keeps its reset time until the next error', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      cubit.attach(const [pdfAttachment]);
      final reset = DateTime.utc(2026, 12, 21, 8);

      final sending = cubit.send(text: 'Review this');
      await pumpEventQueue();
      controller.add(
        ChatErrorEvent(ChatErrorCode.quotaExhausted, retryAt: reset),
      );
      await pumpEventQueue();
      await sending;

      expect(cubit.state.errorCode, ChatErrorCode.quotaExhausted);
      expect(cubit.state.quotaResetAt, reset);

      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      cubit.attach(const [pdfAttachment]);
      await cubit.send(text: 'Again');

      expect(cubit.state.errorCode, ChatErrorCode.network);
      expect(cubit.state.quotaResetAt, isNull);
    });

    test('a stream that closes without done fails with unknown', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = const Stream.empty();
      cubit.attach(const [pdfAttachment]);

      await cubit.send(text: 'Review this');

      expect(cubit.state.messages, hasLength(1));
      expect(cubit.state.errorCode, ChatErrorCode.unknown);
      expect(cubit.state.isBusy, isFalse);
    });

    test('a send while streaming is ignored', () async {
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      cubit.attach(const [pdfAttachment]);

      final sending = cubit.send(text: 'First');
      await pumpEventQueue();
      final messagesBefore = cubit.state.messages;

      await cubit.send(text: 'Second');

      expect(repository.calls, hasLength(1));
      expect(cubit.state.messages, messagesBefore);

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await pumpEventQueue();
      await sending;
      expect(cubit.state.isBusy, isFalse);
    });
  });

  group('open chat', () {
    final savedAt = DateTime.utc(2026, 12, 17, 10);
    final savedConversation = ChatConversation(
      chatId: 'chat-1',
      title: 'Residential Lease',
      messages: [
        UserMessage(
          id: 'msg-1',
          createdAt: savedAt,
          text: 'Review this lease',
          fileCount: 2,
        ),
        AnalysisMessage(
          id: 'msg-2',
          createdAt: savedAt.add(const Duration(minutes: 1)),
          draft: const AnalysisDraft(
            risk: _risk,
            clauses: [_clause],
            keyDates: [
              KeyDate(
                label: 'Renewal',
                date: '2027-06-30',
                kind: KeyDateKind.renewal,
              ),
            ],
            explanationMd: '## Summary\n\nOne sided.',
          ),
          isComplete: true,
          analysisId: 'analysis-1',
        ),
        FollowUpMessage(
          id: 'msg-4',
          createdAt: savedAt.add(const Duration(minutes: 3)),
          markdown: 'Ask for an itemized list.',
          isComplete: true,
        ),
      ],
    );

    test('loads chat id, title and messages', () async {
      repository.fetchResults.add(Result.success(savedConversation));

      await cubit.openChat('chat-1');

      expect(repository.fetchCalls, ['chat-1']);
      expect(cubit.state.chatId, 'chat-1');
      expect(cubit.state.title, 'Residential Lease');
      expect(cubit.state.messages, savedConversation.messages);
      expect(cubit.state.isLoadingChat, isFalse);
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.errorCode, isNull);
    });

    test('a failed load sets the error code and clears loading', () async {
      repository.fetchResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.notFound)),
      );

      await cubit.openChat('missing');

      expect(cubit.state.chatId, isNull);
      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.isLoadingChat, isFalse);
      expect(cubit.state.errorCode, ChatErrorCode.notFound);
    });

    test(
      'opening a chat with a failed analysis shows the aiFailed error',
      () async {
        final conversation = ChatConversation(
          chatId: 'chat-1',
          title: 'Residential Lease',
          messages: [
            UserMessage(
              id: 'msg-1',
              createdAt: savedAt,
              text: 'Review this lease',
              fileCount: 1,
            ),
          ],
          analysisFailed: true,
        );
        repository.fetchResults.add(Result.success(conversation));

        await cubit.openChat('chat-1');

        expect(cubit.state.chatId, 'chat-1');
        expect(cubit.state.messages, conversation.messages);
        expect(cubit.state.isLoadingChat, isFalse);
        expect(cubit.state.isBusy, isFalse);
        expect(cubit.state.errorCode, ChatErrorCode.aiFailed);
      },
    );

    test('loading is ignored by send and reports isLoadingChat', () async {
      repository.pendingFetch = Completer<Result<ChatConversation>>();

      final opening = cubit.openChat('chat-1');
      await pumpEventQueue();

      expect(cubit.state.isLoadingChat, isTrue);
      await cubit.send(text: 'Hello');
      expect(repository.calls, isEmpty);
      expect(cubit.state.messages, isEmpty);

      repository.pendingFetch!.complete(Result.success(savedConversation));
      await opening;

      expect(cubit.state.isLoadingChat, isFalse);
      expect(cubit.state.messages, hasLength(3));
    });

    test('retry after a failed open fetches the same chat again', () async {
      repository.fetchResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      await cubit.openChat('chat-1');
      expect(cubit.state.errorCode, ChatErrorCode.network);
      expect(cubit.state.messages, isEmpty);

      repository.fetchResults.add(Result.success(savedConversation));
      await cubit.retry();

      expect(repository.fetchCalls, ['chat-1', 'chat-1']);
      expect(cubit.state.chatId, 'chat-1');
      expect(cubit.state.messages, savedConversation.messages);
      expect(cubit.state.errorCode, isNull);
    });

    test('resumes a pending follow-up job from its job id', () async {
      final conversation = ChatConversation(
        chatId: 'chat-1',
        title: 'Residential Lease',
        messages: [
          UserMessage(
            id: 'msg-3',
            createdAt: savedAt,
            text: 'What about the deposit?',
            fileCount: 0,
          ),
        ],
        pendingJobId: 'job-2',
        pendingJobKind: ChatJobKind.followUp,
      );
      repository.fetchResults.add(Result.success(conversation));
      repository.streams['job-2'] = Stream.fromIterable(const [
        ChatAnswerEvent('Ask for '),
        ChatAnswerEvent('an itemized list.'),
        ChatDoneEvent(messageId: 'msg-4'),
      ]);

      await cubit.openChat('chat-1');

      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.errorCode, isNull);
      expect(cubit.state.messages, hasLength(2));
      expect(cubit.state.messages.first, conversation.messages.single);
      final answer = cubit.state.messages.last as FollowUpMessage;
      expect(answer.markdown, 'Ask for an itemized list.');
      expect(answer.isComplete, isTrue);
    });

    test('resumes a pending analysis job into a complete analysis', () async {
      final conversation = ChatConversation(
        chatId: 'chat-1',
        title: 'Residential Lease',
        messages: [
          UserMessage(
            id: 'msg-1',
            createdAt: savedAt,
            text: 'Review this',
            fileCount: 1,
          ),
        ],
        pendingJobId: 'job-1',
        pendingJobKind: ChatJobKind.analysis,
      );
      repository.fetchResults.add(Result.success(conversation));
      repository.streams['job-1'] = Stream.fromIterable(const [
        ChatRiskEvent(_risk),
        ChatClauseEvent(_clause),
        ChatKeyDatesEvent([]),
        ChatExplanationEvent('## Summary'),
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'msg-2'),
      ]);

      await cubit.openChat('chat-1');

      expect(cubit.state.messages, hasLength(2));
      final analysis = cubit.state.messages.last as AnalysisMessage;
      expect(analysis.isComplete, isTrue);
      expect(analysis.analysisId, 'analysis-1');
      expect(analysis.draft.risk, _risk);
      expect(analysis.draft.clauses, [_clause]);
      expect(analysis.draft.keyDates, isEmpty);
      expect(analysis.draft.explanationMd, '## Summary');
      expect(cubit.state.isBusy, isFalse);
    });

    test(
      'a pending job error removes the placeholder and shows the code',
      () async {
        final conversation = ChatConversation(
          chatId: 'chat-1',
          title: 'Residential Lease',
          messages: [
            UserMessage(
              id: 'msg-1',
              createdAt: savedAt,
              text: 'Review this',
              fileCount: 1,
            ),
          ],
          pendingJobId: 'job-1',
          pendingJobKind: ChatJobKind.analysis,
        );
        repository.fetchResults.add(Result.success(conversation));
        repository.streams['job-1'] = Stream.fromIterable(const [
          ChatErrorEvent(ChatErrorCode.aiFailed),
        ]);

        await cubit.openChat('chat-1');

        expect(cubit.state.messages, conversation.messages);
        expect(cubit.state.isBusy, isFalse);
        expect(cubit.state.errorCode, ChatErrorCode.aiFailed);
      },
    );
  });

  group('export pdf', () {
    final pdfBytes = Uint8List.fromList([37, 80, 68, 70, 45, 49, 46, 52]);

    test('downloads the report and saves it with a pdf file name', () async {
      repository.exportResults.add(Result.success(pdfBytes));

      final saved = await cubit.exportPdf('analysis-1');

      expect(saved, isTrue);
      expect(repository.exportCalls, ['analysis-1']);
      expect(saver.calls.single.fileName, 'aqdy-report-analysis-1.pdf');
      expect(saver.calls.single.bytes, pdfBytes);
      expect(cubit.state.isExportingPdf, isFalse);
      expect(cubit.state.errorCode, isNull);
    });

    test('shows progress while saving and ignores a second export', () async {
      repository.exportResults.add(Result.success(pdfBytes));
      saver.pending = Completer<bool>();

      final exporting = cubit.exportPdf('analysis-1');
      await pumpEventQueue();

      expect(cubit.state.isExportingPdf, isTrue);
      expect(await cubit.exportPdf('analysis-1'), isFalse);
      expect(repository.exportCalls, ['analysis-1']);

      saver.pending!.complete(true);
      expect(await exporting, isTrue);
      expect(cubit.state.isExportingPdf, isFalse);
    });

    test('cancelling the save dialog is not an error', () async {
      repository.exportResults.add(Result.success(pdfBytes));
      saver.result = false;

      final saved = await cubit.exportPdf('analysis-1');

      expect(saved, isFalse);
      expect(cubit.state.isExportingPdf, isFalse);
      expect(cubit.state.errorCode, isNull);
    });

    test(
      'a repository failure sets the mapped error and skips saving',
      () async {
        repository.exportResults.add(
          const Result.failure(ChatFailure(ChatErrorCode.planLimitReached)),
        );

        final saved = await cubit.exportPdf('analysis-1');

        expect(saved, isFalse);
        expect(cubit.state.isExportingPdf, isFalse);
        expect(cubit.state.errorCode, ChatErrorCode.planLimitReached);
        expect(saver.calls, isEmpty);
      },
    );

    test('a save failure sets unknown and clears the progress flag', () async {
      repository.exportResults.add(Result.success(pdfBytes));
      saver.error = Exception('disk full');

      final saved = await cubit.exportPdf('analysis-1');

      expect(saved, isFalse);
      expect(cubit.state.isExportingPdf, isFalse);
      expect(cubit.state.errorCode, ChatErrorCode.unknown);
    });
  });
}
