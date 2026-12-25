import 'dart:async';

import 'package:aqdy/core/di/injection.dart';
import 'package:aqdy/core/error/result.dart';
import 'package:aqdy/core/l10n/l10n.dart';
import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/core/router/app_routes.dart';
import 'package:aqdy/features/chat/chat_injection.dart';
import 'package:aqdy/features/chat/chat_routes.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_conversation.dart';
import 'package:aqdy/features/chat/domain/entities/chat_event.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:aqdy/features/chat/domain/repositories/chat_repository.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/pages/chat_page.dart';
import 'package:aqdy/shared/widgets/app_shell.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/memory_preferences_store.dart';
import 'helpers/fakes.dart';

void main() {
  testWidgets('going from /chat/a to /chat/b loads the second chat', (
    tester,
  ) async {
    final locator = getIt;
    await locator.reset();
    addTearDown(locator.reset);
    registerChatDependencies(locator);

    final repository = FakeChatRepository()
      ..fetchResults.addAll([
        Result.success(
          ChatConversation(
            chatId: 'chat-a',
            title: 'Lease A',
            messages: [
              UserMessage(
                id: 'msg-a',
                createdAt: DateTime.utc(2026, 12, 20, 9),
                text: 'First contract',
                fileCount: 1,
              ),
            ],
          ),
        ),
        Result.success(
          ChatConversation(
            chatId: 'chat-b',
            title: 'Lease B',
            messages: [
              UserMessage(
                id: 'msg-b',
                createdAt: DateTime.utc(2026, 12, 20, 10),
                text: 'Second contract',
                fileCount: 1,
              ),
            ],
          ),
        ),
      ]);
    locator
      ..unregister<ChatRepository>()
      ..registerLazySingleton<ChatRepository>(() => repository);

    final router = GoRouter(
      initialLocation: AppRoutes.chatFor('chat-a'),
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: chatRoutes,
        ),
      ],
    );
    final localeCubit = LocaleCubit(MemoryPreferencesStore());
    addTearDown(localeCubit.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: localeCubit,
        child: BlocBuilder<LocaleCubit, Locale>(
          builder: (context, locale) => MaterialApp.router(
            routerConfig: router,
            locale: locale,
            supportedLocales: LocaleCubit.supportedLocales,
            localizationsDelegates: [
              ...featureL10nDelegates,
              ...GlobalMaterialLocalizations.delegates,
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('First contract'), findsOneWidget);
    expect(find.text('Lease A', findRichText: true), findsOneWidget);
    expect(repository.fetchCalls, ['chat-a']);

    router.go(AppRoutes.chatFor('chat-b'));
    await tester.pumpAndSettle();

    expect(find.text('Second contract'), findsOneWidget);
    expect(find.text('First contract'), findsNothing);
    expect(find.text('Lease B', findRichText: true), findsOneWidget);
    expect(find.text('Lease A', findRichText: true), findsNothing);
    expect(repository.fetchCalls, ['chat-a', 'chat-b']);

    await tester.pumpWidget(const SizedBox());
    router.dispose();
  });

  testWidgets(
    'a new chat replaces its route without refetching or rebuilding',
    (tester) async {
      final locator = getIt;
      await locator.reset();
      addTearDown(locator.reset);
      registerChatDependencies(locator);

      final picker = FakeAttachmentPicker();
      final repository = FakeChatRepository();
      repository.sendResults.add(const Result.success(analysisJob));
      final controller = StreamController<ChatEvent>();
      addTearDown(controller.close);
      repository.streams[analysisJob.jobId] = controller.stream;
      locator
        ..unregister<AttachmentPicker>()
        ..registerLazySingleton<AttachmentPicker>(() => picker)
        ..unregister<ChatRepository>()
        ..registerLazySingleton<ChatRepository>(() => repository);

      final router = GoRouter(
        initialLocation: AppRoutes.chat,
        routes: [
          ShellRoute(
            builder: (context, state, child) => AppShell(child: child),
            routes: chatRoutes,
          ),
        ],
      );
      final localeCubit = LocaleCubit(MemoryPreferencesStore());
      addTearDown(localeCubit.close);

      await tester.pumpWidget(
        BlocProvider.value(
          value: localeCubit,
          child: BlocBuilder<LocaleCubit, Locale>(
            builder: (context, locale) => MaterialApp.router(
              routerConfig: router,
              locale: locale,
              supportedLocales: LocaleCubit.supportedLocales,
              localizationsDelegates: [
                ...featureL10nDelegates,
                ...GlobalMaterialLocalizations.delegates,
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cubit = tester.element(find.byType(ChatPage)).read<ChatCubit>();
      cubit.attach(const [pdfAttachment]);
      cubit.send(text: 'Review this lease');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(router.state.uri.path, AppRoutes.chatFor('chat-1'));
      expect(repository.fetchCalls, isEmpty);
      expect(find.byType(ChatPage), findsOneWidget);
      expect(tester.element(find.byType(ChatPage)).read<ChatCubit>(), cubit);
      expect(cubit.state.messages, hasLength(2));

      const risk = AnalysisRisk(
        contractTitle: 'Residential Lease',
        riskLevel: RiskLevel.caution,
        summary: 'One sided.',
        parties: [Party(role: 'Landlord', description: 'Owns the flat.')],
        partyBalance: PartyBalance(favoredIndex: null, reason: 'Balanced.'),
      );
      controller.add(const ChatRiskEvent(risk));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        cubit.state.messages.whereType<AnalysisMessage>().single.draft.risk,
        risk,
      );

      controller.add(
        const ChatDoneEvent(analysisId: 'analysis-1', messageId: 'assistant-1'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(router.state.uri.path, AppRoutes.chatFor('chat-1'));
      expect(repository.fetchCalls, isEmpty);
      final analysis = cubit.state.messages.whereType<AnalysisMessage>().single;
      expect(analysis.isComplete, isTrue);
      expect(analysis.analysisId, 'analysis-1');
      expect(picker.clearCalls, 1);

      await tester.pumpWidget(const SizedBox());
      router.dispose();
    },
  );
}
