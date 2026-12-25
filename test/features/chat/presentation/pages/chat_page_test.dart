import 'dart:async';
import 'dart:typed_data';

import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_state.dart';
import 'package:aqdy/features/chat/presentation/pages/chat_page.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_empty_state.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_error_card.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_markdown.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_skeleton.dart';
import 'package:aqdy/features/chat/presentation/widgets/follow_up_message_view.dart';
import 'package:aqdy/features/chat/presentation/widgets/user_message_view.dart';
import 'package:aqdy/shared/widgets/app_chat_input_bar.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_chat.dart';

const _risk = AnalysisRisk(
  contractTitle: 'Residential Lease Agreement',
  riskLevel: RiskLevel.danger,
  summary: 'The lease shifts most obligations to the tenant.',
  parties: [
    Party(role: 'Landlord', description: 'Owns the apartment.'),
    Party(role: 'Tenant', description: 'Rents the apartment.'),
  ],
  partyBalance: PartyBalance(
    favoredIndex: 0,
    reason: 'Most duties favor the landlord.',
  ),
);

const _clause = FlaggedClause(
  title: 'Immediate eviction',
  quote: 'The landlord may terminate immediately without notice.',
  issue: 'There is no cure period.',
  suggestion: 'Require written notice and a 30-day cure period.',
  severity: ClauseSeverity.high,
  category: ClauseCategory.penalty,
);

const _keyDates = [
  KeyDate(
    label: 'Lease renewal',
    date: '2027-06-30',
    kind: KeyDateKind.renewal,
  ),
];

Future<void> _pickFile(
  WidgetTester tester,
  FakeAttachmentPicker picker,
  String fileName, {
  int sizeBytes = 1258291,
  String sourceLabel = 'Choose from device',
}) async {
  picker.next = [
    ChatAttachment(
      name: fileName,
      mimeType: attachmentMimeTypeForFileName(fileName),
      sizeBytes: sizeBytes,
    ),
  ];
  final callsBefore = picker.calls;
  await tester.tap(
    find.descendant(
      of: find.byType(AppChatInputBar),
      matching: find.byIcon(Icons.attach_file),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(sourceLabel));
  await tester.pumpAndSettle();
  expect(picker.calls, callsBefore + 1);
}

Future<FakePdfFileSaver> _pumpCompletedAnalysis(
  WidgetTester tester,
  FakeChatRepository repository, {
  String language = 'en',
  FakePdfFileSaver? saver,
}) async {
  final pdfSaver = saver ?? FakePdfFileSaver();
  final picker = FakeAttachmentPicker();
  repository.sendResults.add(const Result.success(analysisJob));
  repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
    ChatRiskEvent(_risk),
    ChatClauseEvent(_clause),
    ChatKeyDatesEvent(_keyDates),
    ChatExplanationEvent('## Summary\n\nOne sided.'),
    ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
  ]);
  await pumpChat(
    tester,
    repository,
    attachmentPicker: picker,
    pdfFileSaver: pdfSaver,
    language: language,
  );
  await _pickFile(
    tester,
    picker,
    'lease_agreement.pdf',
    sourceLabel: language == 'ar' ? 'اختيار من الجهاز' : 'Choose from device',
  );
  await tester.tap(find.byIcon(Icons.arrow_upward));
  await tester.pumpAndSettle();
  return pdfSaver;
}

void main() {
  group('empty state and composer', () {
    testWidgets('shows greeting and chips; tapping a chip fills composer', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      await pumpChat(tester, repository);

      expect(find.text('Hello.'), findsOneWidget);
      expect(find.text('Audit lease agreement'), findsOneWidget);
      expect(find.byType(AppChatInputBar), findsOneWidget);

      await tester.tap(find.text('Audit lease agreement'));
      await tester.pump();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'Audit lease agreement');
      expect(repository.calls, isEmpty);
      expect(find.text('Hello.'), findsOneWidget);
      expect(
        find.text('Attach a contract (PDF or photo) to start'),
        findsNothing,
      );
    });

    testWidgets('send stays disabled while empty and with no attachment', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      await pumpChat(tester, repository);

      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();

      expect(repository.calls, isEmpty);
      expect(find.byType(ChatErrorCard), findsNothing);
    });

    testWidgets('text-only new chat shows the hint only on send attempt', (
      tester,
    ) async {
      const hint = 'Attach a contract (PDF or photo) to start';
      final repository = FakeChatRepository();
      await pumpChat(tester, repository);

      await tester.enterText(find.byType(TextField), 'Review this lease');
      await tester.pump();
      expect(find.text(hint), findsNothing);

      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      expect(find.text(hint), findsOneWidget);

      expect(repository.calls, isEmpty);
      expect(find.byType(ChatErrorCard), findsNothing);
      // The text is kept so the user can attach a file and send it.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'Review this lease');
    });

    testWidgets('attaching a file clears the hint and sends the typed text', (
      tester,
    ) async {
      const hint = 'Attach a contract (PDF or photo) to start';
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await tester.enterText(find.byType(TextField), 'Review this lease');
      await tester.pump();
      expect(find.text(hint), findsNothing);
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      expect(find.text(hint), findsOneWidget);

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.pump();
      expect(find.text(hint), findsNothing);

      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      expect(repository.calls, hasLength(1));
      expect(repository.calls.single['text'], 'Review this lease');
      final attachments =
          repository.calls.single['attachments'] as List<ChatAttachment>;
      expect(attachments.single.name, 'lease_agreement.pdf');

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('composer shows the character count and 4000-char limit', (
      tester,
    ) async {
      const limitHint = 'Messages can be up to 4,000 characters.';
      final repository = FakeChatRepository();
      await pumpChat(tester, repository);

      expect(find.textContaining(' / 4000'), findsNothing);

      await tester.enterText(find.byType(TextField), 'a' * 4000);
      await tester.pump();
      expect(find.text('4000 / 4000'), findsOneWidget);
      expect(find.text(limitHint), findsNothing);

      await tester.enterText(find.byType(TextField), 'a' * 4001);
      await tester.pump();
      expect(find.text('4001 / 4000'), findsOneWidget);
      expect(find.text(limitHint), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      expect(repository.calls, isEmpty);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text.length, 4001);
    });

    testWidgets('unsupported file shows validation and adds nothing', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await _pickFile(tester, picker, 'meeting_notes.docx');

      expect(
        find.text('Only JPG, PNG, HEIC and PDF files are accepted.'),
        findsOneWidget,
      );
      expect(cubit.state.pendingAttachments, isEmpty);
      expect(find.byType(InputChip), findsNothing);
      expect(repository.calls, isEmpty);
    });

    testWidgets('attach menu offers camera, device and Drive', (tester) async {
      final repository = FakeChatRepository();
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();

      expect(find.text('Add a file'), findsOneWidget);
      expect(find.text('Take a photo'), findsOneWidget);
      expect(find.text('Choose from device'), findsOneWidget);
      expect(find.text('Google Drive'), findsOneWidget);

      // Cancel closes the menu without opening any picker.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(picker.calls, 0);
      expect(cubit.state.pendingAttachments, isEmpty);
    });

    testWidgets('camera and Drive options pass their source to the picker', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Google Drive'));
      await tester.pumpAndSettle();

      expect(picker.sources, [AttachmentSource.camera, AttachmentSource.drive]);
    });

    testWidgets('a picker error shows a localized message', (tester) async {
      final repository = FakeChatRepository();
      final picker = FakeAttachmentPicker()..error = Exception('denied');
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();

      expect(picker.calls, 1);
      expect(
        find.text(
          'Couldn\'t open the camera or file picker. Check permissions and try '
          'again',
        ),
        findsOneWidget,
      );
      expect(cubit.state.pendingAttachments, isEmpty);
    });

    testWidgets('a picker error message is localized in Arabic', (
      tester,
    ) async {
      final picker = FakeAttachmentPicker()..error = Exception('denied');
      await pumpChat(
        tester,
        FakeChatRepository(),
        language: 'ar',
        attachmentPicker: picker,
      );

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('اختيار من الجهاز'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'تعذّر فتح الكاميرا أو منتقي الملفات. تحقّق من الأذونات وحاول مرة '
          'أخرى',
        ),
        findsOneWidget,
      );
    });

    testWidgets('camera capture offers taking another page', (tester) async {
      final repository = FakeChatRepository();
      final picker = FakeAttachmentPicker()..next = const [imageAttachment];
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pumpAndSettle();

      expect(find.text('Photo attached'), findsOneWidget);
      expect(find.text('Take another page'), findsOneWidget);
      expect(cubit.state.pendingAttachments, hasLength(1));

      await tester.tap(find.text('Take another page'));
      await tester.pumpAndSettle();

      expect(picker.sources, [
        AttachmentSource.camera,
        AttachmentSource.camera,
      ]);
      expect(cubit.state.pendingAttachments, hasLength(2));
    });

    testWidgets('dismissing the file picker adds nothing', (tester) async {
      final repository = FakeChatRepository();
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from device'));
      await tester.pumpAndSettle();

      expect(picker.calls, 1);
      expect(cubit.state.pendingAttachments, isEmpty);
      expect(find.byType(InputChip), findsNothing);
      expect(repository.calls, isEmpty);
    });

    testWidgets('valid file shows a chip, can be removed, and sends', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      expect(find.text('lease_agreement.pdf'), findsOneWidget);
      expect(find.text('1.2 MB'), findsOneWidget);

      // Remove and pick again to prove the delete button works.
      await tester.tap(find.byTooltip('Remove file'));
      await tester.pump();
      expect(cubit.state.pendingAttachments, isEmpty);
      await _pickFile(tester, picker, 'lease_agreement.pdf');

      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      expect(repository.calls, hasLength(1));
      final attachments =
          repository.calls.single['attachments'] as List<ChatAttachment>;
      expect(attachments.single.name, 'lease_agreement.pdf');
      expect(repository.calls.single['text'], isNull);
      expect(cubit.state.messages.first, isA<UserMessage>());
      expect(find.text('lease_agreement.pdf'), findsOneWidget);
      // Placeholder analysis shows skeleton blocks while waiting.
      expect(find.byType(ChatSkeletonBox), findsWidgets);
      expect(picker.clearCalls, 0);

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await tester.pumpAndSettle();
      expect(picker.clearCalls, 1);
    });

    testWidgets('composer stays above the keyboard inset', (tester) async {
      final repository = FakeChatRepository();
      await pumpChat(
        tester,
        repository,
        viewInsets: const EdgeInsets.only(bottom: 300),
      );

      final bottom = tester.getBottomLeft(find.byType(AppChatInputBar)).dy;
      expect(bottom, lessThanOrEqualTo(844 - 300));
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
    });

    testWidgets('composer pads above the system navigation bar', (
      tester,
    ) async {
      // FakeViewPadding is in physical pixels; the test view uses dpr 3, so
      // 72 px is a 24 dp system navigation inset.
      tester.view.padding = const FakeViewPadding(bottom: 72);
      tester.view.viewPadding = const FakeViewPadding(bottom: 72);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);

      await pumpChat(tester, FakeChatRepository());

      final screenBottom = tester.view.physicalSize.height / 3;
      final composerBottom = tester
          .getBottomLeft(find.byType(AppChatInputBar))
          .dy;
      expect(composerBottom, lessThanOrEqualTo(screenBottom - 24));
    });

    testWidgets('has no bottom navigation bar', (tester) async {
      await pumpChat(tester, FakeChatRepository());

      expect(find.byType(BottomNavigationBar), findsNothing);
    });
  });

  group('streaming analysis and follow-up', () {
    testWidgets('skeleton shows a wait hint while the analysis is pending', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      expect(find.byType(ChatSkeletonBox), findsWidgets);
      expect(find.text('This can take a few minutes'), findsOneWidget);

      controller.add(const ChatRiskEvent(_risk));
      await tester.pumpAndSettle();
      expect(find.text('This can take a few minutes'), findsNothing);
    });

    testWidgets(
      'scrolls to the new answer once and not on every streaming chunk',
      (tester) async {
        final savedAt = DateTime.utc(2026, 12, 17, 10);
        final repository = FakeChatRepository();
        repository.fetchResults.add(
          Result.success(
            ChatConversation(
              chatId: 'chat-1',
              title: 'Residential Lease',
              messages: [
                UserMessage(
                  id: 'msg-1',
                  createdAt: savedAt,
                  text: 'Review this lease',
                  fileCount: 1,
                ),
                AnalysisMessage(
                  id: 'msg-2',
                  createdAt: savedAt,
                  draft: const AnalysisDraft(
                    risk: _risk,
                    clauses: [_clause],
                    keyDates: _keyDates,
                    explanationMd: '## Summary\n\nOne sided.',
                  ),
                  isComplete: true,
                  analysisId: 'analysis-1',
                ),
                for (var i = 0; i < 8; i++)
                  FollowUpMessage(
                    id: 'follow-$i',
                    createdAt: savedAt,
                    markdown: 'Answer $i\n\nMore details about the contract.',
                    isComplete: true,
                  ),
              ],
            ),
          ),
        );
        repository.sendResults.add(const Result.success(followUpJob));
        final controller = StreamController<ChatEvent>();
        addTearDown(() async {
          if (controller.hasListener) {
            await controller.close();
          } else {
            unawaited(controller.close());
          }
        });
        repository.streams[followUpJob.jobId] = controller.stream;
        final cubit = await pumpChat(tester, repository);
        await cubit.openChat('chat-1');
        await tester.pumpAndSettle();

        final list = find.descendant(
          of: find.byType(ChatPage),
          matching: find.byType(ListView),
        );
        ScrollController scrollController() =>
            tester.widget<ListView>(list).controller!;

        // Opening a saved chat leaves the view at the top.
        expect(scrollController().offset, 0);

        await tester.enterText(
          find.byType(TextField),
          'What about the deposit?',
        );
        await tester.pump();
        await tester.tap(find.byIcon(Icons.arrow_upward));
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();

        // Sending brings the start of the new answer into view once.
        expect(find.byType(FollowUpMessageView).last, findsOneWidget);
        final answerOffset = scrollController().offset;
        expect(answerOffset, greaterThan(0));
        final answerTop = tester
            .getTopLeft(find.byType(FollowUpMessageView).last)
            .dy;
        expect(answerTop, lessThan(600));

        // Scroll back up to keep reading earlier messages while the answer
        // streams in.
        await tester.drag(list, const Offset(0, 300));
        await tester.pumpAndSettle();
        final readingOffset = scrollController().offset;
        expect(readingOffset, lessThan(answerOffset));
        expect(
          readingOffset,
          lessThan(scrollController().position.maxScrollExtent),
        );

        controller.add(
          const ChatAnswerEvent('Ask for an **itemized** statement. '),
        );
        await tester.pumpAndSettle();
        expect(
          scrollController().offset,
          moreOrLessEquals(readingOffset, epsilon: 0.5),
        );

        controller.add(const ChatAnswerEvent('Also mention the deposit.'));
        await tester.pumpAndSettle();
        expect(
          scrollController().offset,
          moreOrLessEquals(readingOffset, epsilon: 0.5),
        );
      },
    );

    testWidgets('skeleton -> analysis card -> follow-up bubble renders', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final analysisController = StreamController<ChatEvent>();
      addTearDown(analysisController.close);
      repository.streams[analysisJob.jobId] = analysisController.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      expect(find.byType(ChatSkeletonBox), findsWidgets);
      expect(find.text('Danger'), findsNothing);

      analysisController.add(const ChatRiskEvent(_risk));
      await tester.pumpAndSettle();

      expect(find.text('Danger'), findsWidgets);
      expect(find.text('Risk level'), findsOneWidget);
      expect(find.text('Balance'), findsOneWidget);
      expect(find.text('Landlord'), findsWidgets);
      expect(find.text('Most duties favor the landlord.'), findsOneWidget);
      expect(
        find.text('The lease shifts most obligations to the tenant.'),
        findsOneWidget,
      );
      // Clauses and key dates are still pending skeletons.
      expect(find.byType(ChatSkeletonBox), findsWidgets);

      analysisController.add(const ChatClauseEvent(_clause));
      await tester.pumpAndSettle();
      expect(find.text('Immediate eviction'), findsOneWidget);
      expect(
        find.text('The landlord may terminate immediately without notice.'),
        findsOneWidget,
      );
      expect(find.text('There is no cure period.'), findsOneWidget);
      expect(
        find.text('Require written notice and a 30-day cure period.'),
        findsOneWidget,
      );
      expect(find.text('High'), findsOneWidget);
      expect(find.text('Penalty'), findsOneWidget);
      expect(find.text('Copy suggestion'), findsOneWidget);

      analysisController.add(const ChatKeyDatesEvent(_keyDates));
      await tester.pumpAndSettle();
      expect(find.text('1 flag'), findsOneWidget);
      expect(find.text('Lease renewal'), findsOneWidget);
      expect(find.text('Jun 30, 2027'), findsOneWidget);

      analysisController.add(
        const ChatExplanationEvent('## What the contract says\n\n'),
      );
      analysisController.add(
        const ChatExplanationEvent(
          'The lease **heavily favors the landlord**.',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChatMarkdown), findsOneWidget);
      expect(find.textContaining('What the contract says'), findsOneWidget);
      expect(
        find.textContaining('heavily favors the landlord'),
        findsOneWidget,
      );
      expect(
        find.textContaining('not a substitute for licensed legal advice'),
        findsOneWidget,
      );

      analysisController.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChatSkeletonBox), findsNothing);

      // Follow-up: no files, reuses the chat.
      repository.sendResults.add(const Result.success(followUpJob));
      final followUpController = StreamController<ChatEvent>();
      addTearDown(followUpController.close);
      repository.streams[followUpJob.jobId] = followUpController.stream;

      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'What about the deposit?');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();

      expect(repository.calls.last['chatId'], 'chat-1');
      expect(repository.calls.last['attachments'], isEmpty);
      expect(find.byType(FollowUpMessageView), findsOneWidget);
      expect(find.byType(ChatSkeletonLines), findsOneWidget);

      followUpController.add(
        const ChatAnswerEvent('Ask for an **itemized statement**.'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('itemized statement'), findsOneWidget);

      followUpController.add(const ChatDoneEvent(messageId: 'assistant-2'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatSkeletonLines), findsNothing);
      expect(find.textContaining('itemized statement'), findsOneWidget);

      final cubit = tester.element(find.byType(ChatPage)).read<ChatCubit>();
      expect(cubit.state.isBusy, isFalse);
    });

    testWidgets(
      'send failure shows localized error card and restores the file',
      (tester) async {
        final repository = FakeChatRepository();
        repository.sendResults.add(
          const Result.failure(ChatFailure(ChatErrorCode.planLimitReached)),
        );
        final picker = FakeAttachmentPicker();
        final cubit = await pumpChat(
          tester,
          repository,
          attachmentPicker: picker,
        );

        await _pickFile(tester, picker, 'lease_agreement.pdf');
        await tester.tap(find.byIcon(Icons.arrow_upward));
        await tester.pumpAndSettle();

        expect(cubit.state.messages, isEmpty);
        expect(find.byType(ChatErrorCard), findsOneWidget);
        expect(
          find.text("You reached your plan's monthly limit"),
          findsOneWidget,
        );
        expect(find.text("Couldn't finish"), findsOneWidget);
        // Only the restored chip in the composer; no failed message bubble.
        expect(find.text('lease_agreement.pdf'), findsOneWidget);
        expect(find.byType(InputChip), findsOneWidget);
      },
    );

    testWidgets('a failed send restores the typed text and file chip', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.enterText(find.byType(TextField), 'Please check clause 4');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();

      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.pendingAttachments.single.name, 'lease_agreement.pdf');
      expect(find.byType(InputChip), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'Please check clause 4');
    });

    testWidgets('resending after a failed send shows the message once', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.enterText(find.byType(TextField), 'Please check clause 4');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();
      expect(cubit.state.messages, isEmpty);

      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      expect(repository.calls, hasLength(2));
      expect(find.text('Please check clause 4'), findsOneWidget);
      expect(cubit.state.messages.whereType<UserMessage>(), hasLength(1));

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await tester.pumpAndSettle();
      expect(cubit.state.messages.whereType<UserMessage>(), hasLength(1));
    });

    testWidgets('job error removes partial answer and shows error card', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      controller.add(const ChatRiskEvent(_risk));
      controller.add(const ChatErrorEvent(ChatErrorCode.aiFailed));
      await tester.pumpAndSettle();

      expect(find.byType(ChatErrorCard), findsOneWidget);
      expect(
        find.text('Aqdy could not finish this review. Try again'),
        findsOneWidget,
      );
      expect(find.text('Danger'), findsNothing);
    });

    testWidgets('Try again on the error card retries the failed analysis', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();
      controller.add(const ChatErrorEvent(ChatErrorCode.aiFailed));
      await tester.pumpAndSettle();

      expect(find.byType(ChatErrorCard), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(cubit.state.pendingAttachments, hasLength(1));

      repository.sendResults.add(const Result.success(analysisJob));
      repository.streams[analysisJob.jobId] = Stream.fromIterable(const [
        ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      ]);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(repository.calls, hasLength(2));
      expect(repository.calls.last['attachments'], hasLength(1));
      expect(find.byType(ChatErrorCard), findsNothing);
      expect(cubit.state.pendingAttachments, isEmpty);
      expect(cubit.state.messages.whereType<UserMessage>(), hasLength(1));
      expect(picker.clearCalls, 1);
    });

    testWidgets('a quota error says the AI limit resets at a local time', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      final reset = DateTime.utc(2026, 12, 21, 8);
      controller.add(
        ChatErrorEvent(ChatErrorCode.quotaExhausted, retryAt: reset),
      );
      await tester.pumpAndSettle();

      final time = DateFormat.MMMd('en').add_jm().format(reset.toLocal());
      expect(
        find.text(
          "Aqdy's free AI limit for today (Gemini free tier) is used up. "
          'It resets at $time. Try again then',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(DateFormat.MMMd('en').format(reset.toLocal())),
        findsOneWidget,
      );
    });

    testWidgets('error messages follow errors are cleared on the next send', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      final picker = FakeAttachmentPicker();
      final cubit = await pumpChat(
        tester,
        repository,
        attachmentPicker: picker,
      );

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();
      expect(
        find.text('No connection. Check your internet and try again'),
        findsOneWidget,
      );
      expect(cubit.state.errorCode, ChatErrorCode.network);
    });
  });

  group('export PDF', () {
    testWidgets('appears only after the analysis finishes with an id', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(tester, repository, attachmentPicker: picker);

      await _pickFile(tester, picker, 'lease_agreement.pdf');
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();
      expect(find.byTooltip('Export PDF'), findsNothing);

      controller.add(const ChatRiskEvent(_risk));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Export PDF'), findsNothing);
      expect(
        find.text('Residential Lease Agreement', findRichText: true),
        findsOneWidget,
      );

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Export PDF'), findsOneWidget);
    });

    testWidgets('downloads and saves, then confirms with a snackbar', (
      tester,
    ) async {
      final pdfBytes = Uint8List.fromList([37, 80, 68, 70, 45]);
      final repository = FakeChatRepository();
      repository.exportResults.add(Result.success(pdfBytes));
      final saver = await _pumpCompletedAnalysis(tester, repository);

      await tester.tap(find.byTooltip('Export PDF'));
      await tester.pumpAndSettle();

      expect(repository.exportCalls, ['analysis-1']);
      expect(saver.calls.single.fileName, 'aqdy-report-analysis-1.pdf');
      expect(saver.calls.single.bytes, pdfBytes);
      expect(find.text('PDF saved'), findsOneWidget);
      expect(find.byType(ChatErrorCard), findsNothing);
    });

    testWidgets('shows progress and disables the action while saving', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.exportResults.add(
        Result.success(Uint8List.fromList([37, 80, 68, 70])),
      );
      final saver = FakePdfFileSaver()..pending = Completer<bool>();
      await _pumpCompletedAnalysis(tester, repository, saver: saver);

      await tester.tap(find.byTooltip('Export PDF'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byTooltip('Export PDF'));
      await tester.pump();
      expect(repository.exportCalls, hasLength(1));

      saver.pending!.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('PDF saved'), findsOneWidget);
    });

    testWidgets('a plan-limit failure shows the localized error card', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.exportResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.planLimitReached)),
      );
      final saver = await _pumpCompletedAnalysis(tester, repository);

      await tester.tap(find.byTooltip('Export PDF'));
      await tester.pumpAndSettle();

      expect(saver.calls, isEmpty);
      expect(find.byType(ChatErrorCard), findsOneWidget);
      expect(
        find.text("You reached your plan's monthly limit"),
        findsOneWidget,
      );
      expect(find.text('PDF saved'), findsNothing);
      expect(find.text('Upgrade'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('cancelling the save dialog is silent', (tester) async {
      final repository = FakeChatRepository();
      repository.exportResults.add(
        Result.success(Uint8List.fromList([37, 80, 68, 70])),
      );
      final saver = FakePdfFileSaver()..result = false;
      await _pumpCompletedAnalysis(tester, repository, saver: saver);

      await tester.tap(find.byTooltip('Export PDF'));
      await tester.pumpAndSettle();

      expect(saver.calls, hasLength(1));
      expect(find.text('PDF saved'), findsNothing);
      expect(find.byType(ChatErrorCard), findsNothing);
    });
  });

  group('reopen chat', () {
    final savedAt = DateTime.utc(2026, 12, 17, 10);

    ChatConversation savedChat({int fileCount = 2}) => ChatConversation(
      chatId: 'chat-1',
      title: 'Residential Lease',
      messages: [
        UserMessage(
          id: 'msg-1',
          createdAt: savedAt,
          text: 'Review this lease',
          fileCount: fileCount,
        ),
        AnalysisMessage(
          id: 'msg-2',
          createdAt: savedAt.add(const Duration(minutes: 1)),
          draft: const AnalysisDraft(
            risk: _risk,
            clauses: [_clause],
            keyDates: _keyDates,
            explanationMd: '## Summary\n\nOne sided.',
          ),
          isComplete: true,
          analysisId: 'analysis-1',
        ),
      ],
    );

    testWidgets('a reopened message shows one files-count card', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(Result.success(savedChat(fileCount: 2)));
      final cubit = await pumpChat(tester, repository);

      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      expect(repository.fetchCalls, ['chat-1']);
      expect(find.text('Review this lease'), findsOneWidget);
      expect(find.text('2 files'), findsOneWidget);
      expect(find.text('lease.pdf'), findsNothing);
    });

    testWidgets('the message list builds children lazily', (tester) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(
        Result.success(
          ChatConversation(
            chatId: 'chat-1',
            title: 'Long Lease',
            messages: [
              for (var i = 0; i < 80; i++)
                UserMessage(
                  id: 'msg-$i',
                  createdAt: savedAt,
                  text: 'Message $i',
                  fileCount: 1,
                ),
            ],
          ),
        ),
      );
      final cubit = await pumpChat(tester, repository);
      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      final list = find.descendant(
        of: find.byType(ChatPage),
        matching: find.byType(ListView),
      );
      expect(
        tester.widget<ListView>(list).childrenDelegate,
        isA<SliverChildBuilderDelegate>(),
      );
      expect(find.byType(UserMessageView), findsWidgets);
      expect(
        tester.widgetList(find.byType(UserMessageView)).length,
        lessThan(80),
      );
    });

    testWidgets('Try again re-opens a chat that failed to load', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.network)),
      );
      final cubit = await pumpChat(tester, repository);

      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();
      expect(find.byType(ChatErrorCard), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      repository.fetchResults.add(Result.success(savedChat(fileCount: 1)));
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.pump();

      expect(repository.fetchCalls, ['chat-1', 'chat-1']);
      expect(cubit.state.isLoadingChat, isFalse);
      expect(cubit.state.messages, hasLength(2));
      expect(find.byType(ChatErrorCard), findsNothing);
      expect(find.byType(ChatSkeletonBox), findsNothing);
      expect(find.byType(ChatEmptyState), findsNothing);
      await tester.drag(
        find.descendant(
          of: find.byType(ChatPage),
          matching: find.byType(ListView),
        ),
        const Offset(0, 3000),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UserMessageView), findsOneWidget);
      expect(find.text('Review this lease'), findsOneWidget);
    });

    testWidgets('a single reopened file uses the singular', (tester) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(Result.success(savedChat(fileCount: 1)));
      final cubit = await pumpChat(tester, repository);

      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      expect(find.text('1 file'), findsOneWidget);
    });

    testWidgets('the files-count card is localized and RTL in Arabic', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(Result.success(savedChat(fileCount: 2)));
      final cubit = await pumpChat(tester, repository, language: 'ar');

      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      expect(find.text('ملفان'), findsOneWidget);
      final element = tester.element(find.text('ملفان'));
      expect(Directionality.of(element), TextDirection.rtl);
    });

    testWidgets(
      'a reopened failed analysis shows the error card instead of a skeleton',
      (tester) async {
        final repository = FakeChatRepository();
        repository.fetchResults.add(
          Result.success(
            ChatConversation(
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
            ),
          ),
        );
        final cubit = await pumpChat(tester, repository);

        await cubit.openChat('chat-1');
        await tester.pumpAndSettle();

        expect(find.text('Review this lease'), findsOneWidget);
        expect(find.text('1 file'), findsOneWidget);
        expect(find.byType(ChatErrorCard), findsOneWidget);
        expect(
          find.text('Aqdy could not finish this review. Try again'),
          findsOneWidget,
        );
        expect(find.byType(ChatSkeletonBox), findsNothing);
      },
    );

    testWidgets('a stored analysis that failed to load shows an inline error', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(
        Result.success(
          ChatConversation(
            chatId: 'chat-1',
            title: 'Residential Lease',
            messages: [
              UserMessage(
                id: 'msg-1',
                createdAt: savedAt,
                text: 'Review this lease',
                fileCount: 1,
              ),
              AnalysisMessage(
                id: 'msg-2',
                createdAt: savedAt,
                analysisId: 'analysis-1',
                loadFailed: true,
              ),
              FollowUpMessage(
                id: 'msg-3',
                createdAt: savedAt,
                markdown: 'Keep the deposit.',
                isComplete: true,
              ),
            ],
          ),
        ),
      );
      final cubit = await pumpChat(tester, repository);

      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      expect(find.byType(ChatErrorCard), findsOneWidget);
      expect(
        find.text('Aqdy could not finish this review. Try again'),
        findsOneWidget,
      );
      expect(find.text('Keep the deposit.'), findsOneWidget);
      expect(cubit.state.errorCode, isNull);
    });

    testWidgets('shows the error card when opening fails with no messages', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(
        const Result.failure(ChatFailure(ChatErrorCode.notFound)),
      );
      final cubit = await pumpChat(tester, repository);

      await cubit.openChat('missing');
      await tester.pumpAndSettle();

      expect(find.byType(ChatErrorCard), findsOneWidget);
      expect(find.text('This chat no longer exists'), findsOneWidget);
    });

    testWidgets('shows a skeleton while the saved chat loads', (tester) async {
      final repository = FakeChatRepository();
      repository.pendingFetch = Completer<Result<ChatConversation>>();
      final cubit = await pumpChat(tester, repository);

      final opening = cubit.openChat('chat-1');
      await tester.pump();
      await tester.pump();

      expect(find.byType(ChatSkeletonBox), findsWidgets);
      expect(find.text('Hello.'), findsNothing);

      repository.pendingFetch!.complete(Result.success(savedChat()));
      await opening;
      await tester.pumpAndSettle();

      expect(find.byType(ChatSkeletonBox), findsNothing);
      expect(find.text('Review this lease'), findsOneWidget);
    });

    testWidgets('a follow-up sent after reopening uses the saved chat id', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(Result.success(savedChat(fileCount: 1)));
      repository.sendResults.add(const Result.success(followUpJob));
      repository.streams[followUpJob.jobId] = Stream.fromIterable(const [
        ChatAnswerEvent('Ask for an itemized list.'),
        ChatDoneEvent(messageId: 'assistant-2'),
      ]);
      final cubit = await pumpChat(tester, repository);

      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'What about the deposit?');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pumpAndSettle();

      expect(repository.calls.single['chatId'], 'chat-1');
      expect(repository.calls.single['text'], 'What about the deposit?');
      expect(cubit.state.messages, hasLength(4));
      final followUp = cubit.state.messages.last as FollowUpMessage;
      expect(followUp.markdown, 'Ask for an itemized list.');
      expect(followUp.isComplete, isTrue);
      final answer = find.text('Ask for an itemized list.');
      await tester.drag(
        find.descendant(
          of: find.byType(ChatPage),
          matching: find.byType(ListView),
        ),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(answer, findsWidgets);
    });

    testWidgets(
      'a text-only follow-up in a failed chat shows the hint and does not send',
      (tester) async {
        const hint =
            "The review didn't finish. Attach the contract again to start a "
            'new review.';
        final repository = FakeChatRepository();
        repository.fetchResults.add(
          Result.success(
            ChatConversation(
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
            ),
          ),
        );
        final picker = FakeAttachmentPicker();
        final cubit = await pumpChat(
          tester,
          repository,
          attachmentPicker: picker,
        );
        await cubit.openChat('chat-1');
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField),
          'What about the deposit?',
        );
        await tester.pump();
        expect(find.text(hint), findsNothing);

        await tester.tap(find.byIcon(Icons.arrow_upward));
        await tester.pump();
        expect(find.text(hint), findsOneWidget);
        expect(repository.calls, isEmpty);
        expect(cubit.state.messages, hasLength(1));
        expect(
          cubit.state.composerIssue,
          ComposerIssue.analysisContractRequired,
        );

        repository.sendResults.add(const Result.success(analysisJob));
        final controller = StreamController<ChatEvent>();
        addTearDown(controller.close);
        repository.streams[analysisJob.jobId] = controller.stream;
        await _pickFile(tester, picker, 'lease_agreement.pdf');
        await tester.pump();
        expect(find.text(hint), findsNothing);

        await tester.tap(find.byIcon(Icons.arrow_upward));
        await tester.pump();
        await tester.pump();
        expect(repository.calls, hasLength(1));
        expect(repository.calls.single['chatId'], 'chat-1');
        expect(repository.calls.single['text'], 'What about the deposit?');

        controller.add(
          const ChatDoneEvent(
            analysisId: 'analysis-1',
            messageId: 'assistant-1',
          ),
        );
        await tester.pumpAndSettle();
      },
    );
  });

  group('text direction', () {
    testWidgets('English analysis blocks stay LTR inside the Arabic app', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      await _pumpCompletedAnalysis(tester, repository, language: 'ar');

      final summary = find.text(_risk.summary);
      expect(Directionality.of(tester.element(summary)), TextDirection.ltr);
      for (final text in [
        _clause.title,
        _clause.quote,
        _clause.issue,
        _clause.suggestion,
        _keyDates.first.label,
      ]) {
        final finder = find.text(text);
        expect(finder, findsOneWidget, reason: text);
        expect(
          Directionality.of(tester.element(finder)),
          TextDirection.ltr,
          reason: text,
        );
      }
      final explanation = find.textContaining('One sided.');
      expect(explanation, findsOneWidget);
      expect(Directionality.of(tester.element(explanation)), TextDirection.ltr);
    });

    testWidgets('Arabic analysis blocks stay RTL inside the English app', (
      tester,
    ) async {
      const riskAr = AnalysisRisk(
        contractLanguage: ContractLanguage.arabic,
        contractTitle: 'عقد إيجار',
        riskLevel: RiskLevel.danger,
        summary: 'هذا العقد يحمّل المستأجر التزامات كثيرة.',
        parties: [Party(role: 'المالك', description: 'يملك الشقة.')],
        partyBalance: PartyBalance(favoredIndex: 0, reason: 'يفيد المالك.'),
      );
      const clauseAr = FlaggedClause(
        title: 'إخلاء فوري',
        quote: 'للمالك إنهاء العقد فورًا دون إشعار.',
        issue: 'لا توجد مهلة لتصحيح المخالفة.',
        suggestion: 'اشترط إشعارًا كتابيًا ومهلة ثلاثين يومًا.',
        severity: ClauseSeverity.high,
        category: ClauseCategory.termination,
      );
      const keyDateAr = KeyDate(
        label: 'تجديد الإيجار',
        date: '2027-06-30',
        kind: KeyDateKind.renewal,
      );
      final savedAt = DateTime.utc(2026, 12, 17, 10);
      final repository = FakeChatRepository();
      repository.fetchResults.add(
        Result.success(
          ChatConversation(
            chatId: 'chat-1',
            title: 'Residential Lease',
            messages: [
              UserMessage(
                id: 'msg-1',
                createdAt: savedAt,
                text: 'راجع العقد',
                fileCount: 1,
              ),
              AnalysisMessage(
                id: 'msg-2',
                createdAt: savedAt.add(const Duration(minutes: 1)),
                analysisId: 'analysis-1',
                isComplete: true,
                draft: const AnalysisDraft(
                  risk: riskAr,
                  clauses: [clauseAr],
                  keyDates: [keyDateAr],
                  explanationMd: '## ملخص\n\nالعقد غير متوازن.',
                ),
              ),
            ],
          ),
        ),
      );
      final cubit = await pumpChat(tester, repository);
      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      for (final text in [
        riskAr.summary,
        riskAr.partyBalance.reason,
        clauseAr.title,
        clauseAr.quote,
        clauseAr.issue,
        clauseAr.suggestion,
        keyDateAr.label,
      ]) {
        final finder = find.text(text);
        expect(finder, findsOneWidget, reason: text);
        expect(
          Directionality.of(tester.element(finder)),
          TextDirection.rtl,
          reason: text,
        );
      }
      final explanation = find.textContaining('العقد غير متوازن');
      expect(explanation, findsOneWidget);
      expect(Directionality.of(tester.element(explanation)), TextDirection.rtl);
    });
  });

  group('Arabic', () {
    testWidgets('renders RTL with Arabic strings', (tester) async {
      final repository = FakeChatRepository();
      await pumpChat(tester, repository, language: 'ar');

      expect(find.text('أهلًا.'), findsOneWidget);
      expect(find.text('افحص البنود الاستغلالية المخفية'), findsOneWidget);
      final element = tester.element(find.text('أهلًا.'));
      expect(Directionality.of(element), TextDirection.rtl);
      expect(find.byType(AppChatInputBar), findsOneWidget);
    });

    testWidgets('attach menu shows Arabic options', (tester) async {
      await pumpChat(tester, FakeChatRepository(), language: 'ar');

      await tester.tap(find.byIcon(Icons.attach_file));
      await tester.pumpAndSettle();

      expect(find.text('إضافة ملف'), findsOneWidget);
      expect(find.text('التقاط صورة'), findsOneWidget);
      expect(find.text('اختيار من الجهاز'), findsOneWidget);
      expect(find.text('جوجل درايف'), findsOneWidget);
      expect(find.text('إلغاء'), findsOneWidget);
    });

    testWidgets('analysis wait hint is localized and RTL', (tester) async {
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      final picker = FakeAttachmentPicker();
      await pumpChat(
        tester,
        repository,
        language: 'ar',
        attachmentPicker: picker,
      );

      await _pickFile(
        tester,
        picker,
        'lease_agreement.pdf',
        sourceLabel: 'اختيار من الجهاز',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      await tester.pump();

      final hint = find.text('قد يستغرق هذا بضع دقائق');
      expect(hint, findsOneWidget);
      expect(Directionality.of(tester.element(hint)), TextDirection.rtl);

      controller.add(const ChatRiskEvent(_risk));
      await tester.pumpAndSettle();
      expect(hint, findsNothing);
    });

    testWidgets('failed chat follow-up hint is localized and RTL', (
      tester,
    ) async {
      final repository = FakeChatRepository();
      repository.fetchResults.add(
        Result.success(
          ChatConversation(
            chatId: 'chat-1',
            title: 'Residential Lease',
            messages: [
              UserMessage(
                id: 'msg-1',
                createdAt: DateTime.utc(2026, 12, 17, 10),
                text: 'Review this lease',
                fileCount: 1,
              ),
            ],
            analysisFailed: true,
          ),
        ),
      );
      final cubit = await pumpChat(tester, repository, language: 'ar');
      await cubit.openChat('chat-1');
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ماذا عن التأمين؟');
      await tester.pump();

      final hint = find.text(
        'لم تكتمل المراجعة. أرفق العقد مرة أخرى لبدء مراجعة جديدة.',
      );
      expect(hint, findsNothing);

      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      expect(hint, findsOneWidget);
      expect(Directionality.of(tester.element(hint)), TextDirection.rtl);
    });

    testWidgets(
      'composer character count and limit hint are localized and RTL',
      (tester) async {
        final repository = FakeChatRepository();
        await pumpChat(tester, repository, language: 'ar');

        await tester.enterText(find.byType(TextField), 'a' * 4001);
        await tester.pump();

        final counter = find.text('4001 / 4000');
        expect(counter, findsOneWidget);
        expect(Directionality.of(tester.element(counter)), TextDirection.rtl);
        final limit = find.text('يمكن أن يصل نص الرسالة إلى 4000 حرف.');
        expect(limit, findsOneWidget);
        expect(Directionality.of(tester.element(limit)), TextDirection.rtl);
      },
    );

    testWidgets('export PDF action is localized and RTL', (tester) async {
      final repository = FakeChatRepository();
      repository.exportResults.add(
        Result.success(Uint8List.fromList([37, 80, 68, 70])),
      );
      await _pumpCompletedAnalysis(tester, repository, language: 'ar');

      final action = find.byTooltip('تصدير PDF');
      expect(action, findsOneWidget);
      expect(Directionality.of(tester.element(action)), TextDirection.rtl);

      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.text('تم حفظ ملف PDF'), findsOneWidget);
    });
  });
}
