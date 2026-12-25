import 'package:aqdy/core/config/app_config.dart';
import 'package:aqdy/core/di/injection.dart';
import 'package:aqdy/core/l10n/l10n.dart';
import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:aqdy/core/network/sse_reader.dart';
import 'package:aqdy/core/router/app_routes.dart';
import 'package:aqdy/features/chat/chat_injection.dart';
import 'package:aqdy/features/chat/chat_routes.dart';
import 'package:aqdy/features/chat/data/datasources/api_chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/cached_chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/fake_chat_data_source.dart';
import 'package:aqdy/features/chat/data/datasources/json_cache.dart';
import 'package:aqdy/features/chat/data/datasources/file_picker_attachment_picker.dart';
import 'package:aqdy/features/chat/data/datasources/file_picker_pdf_saver.dart';
import 'package:aqdy/features/chat/data/repositories/chat_repository_impl.dart';
import 'package:aqdy/features/chat/data/services/chat_prefetch.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:aqdy/features/chat/domain/repositories/chat_repository.dart';
import 'package:aqdy/features/chat/domain/repositories/pdf_file_saver.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/pages/chat_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/memory_preferences_store.dart';
import 'helpers/fake_json_cache.dart';

class _RecordingChatDataSource extends FakeChatDataSource {
  final fetched = <String>[];

  @override
  Future<Map<String, dynamic>> fetchChat(String chatId) {
    fetched.add(chatId);
    return super.fetchChat(chatId);
  }
}

void main() {
  GetIt setUpGetIt({String baseUrl = ''}) {
    final getIt = GetIt.asNewInstance();
    final dio = Dio(
      BaseOptions(baseUrl: baseUrl.isEmpty ? 'http://localhost' : baseUrl),
    );
    getIt
      ..registerSingleton(
        AppConfig.resolve(environmentName: 'dev', rawBaseUrl: baseUrl),
      )
      ..registerSingleton(const DioExceptionMapper())
      ..registerSingleton(dio)
      ..registerSingleton(SseReader(dio, const DioExceptionMapper()))
      ..registerSingleton(LocaleCubit(MemoryPreferencesStore()));
    addTearDown(dio.close);
    addTearDown(getIt.reset);
    return getIt;
  }

  test('registers the fake source when no backend is configured', () {
    final getIt = setUpGetIt();

    registerChatDependencies(getIt);

    expect(getIt<ChatDataSource>(), isA<FakeChatDataSource>());
    expect(getIt<ChatRepository>(), isA<ChatRepositoryImpl>());
    expect(getIt<AttachmentPicker>(), isA<FilePickerAttachmentPicker>());
    expect(getIt<PdfFileSaver>(), isA<FilePickerPdfSaver>());
    expect(getIt.isRegistered<ChatCubit>(), isTrue);
    final first = getIt<ChatCubit>();
    final second = getIt<ChatCubit>();
    expect(identical(first, second), isFalse);
    first.close();
    second.close();
  });

  test('registers the real API source when BASE_URL is set', () {
    final getIt = setUpGetIt(baseUrl: 'http://10.0.2.2:5000');

    registerChatDependencies(getIt);

    expect(getIt<ChatDataSource>(), isA<ApiChatDataSource>());
    final cubit = getIt<ChatCubit>();
    expect(cubit, isA<ChatCubit>());
    cubit.close();
  });

  test('wraps the API source with the cache when a cache is registered', () {
    final getIt = setUpGetIt(baseUrl: 'http://10.0.2.2:5000');
    getIt.registerSingleton<JsonCache>(FakeJsonCache());

    registerChatDependencies(getIt);

    expect(getIt<ChatDataSource>(), isA<CachedChatDataSource>());
  });

  test('registers the chat prefetcher', () {
    final getIt = setUpGetIt(baseUrl: 'http://10.0.2.2:5000');
    getIt.registerSingleton<JsonCache>(FakeJsonCache());

    registerChatDependencies(getIt);

    expect(getIt<ChatPrefetch>(), isA<ChatPrefetch>());
  });

  test('passes the cache to the chat repository', () async {
    final getIt = setUpGetIt(baseUrl: 'http://10.0.2.2:5000');
    final cache = FakeJsonCache()
      ..seed('chat_chat-1', 'chat', {
        'chat_id': 'chat-1',
        'title': 'Lease',
        'created_at': '2026-12-17T10:00:00Z',
        'messages': <Object>[],
        'pending_job_id': null,
      });
    getIt.registerSingleton<JsonCache>(cache);

    registerChatDependencies(getIt);

    final conversation = await getIt<ChatRepository>().savedChat('chat-1');
    expect(conversation?.chatId, 'chat-1');
  });

  test('declares the chat routes inside the shell', () {
    expect(chatRoutes.whereType<GoRoute>().map((route) => route.path), [
      AppRoutes.chat,
      AppRoutes.chatWithId,
    ]);
  });

  testWidgets('a /chat/:id route opens that chat id', (tester) async {
    final locator = getIt;
    await locator.reset();
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    locator
      ..registerSingleton(
        AppConfig.resolve(environmentName: 'dev', rawBaseUrl: ''),
      )
      ..registerSingleton(const DioExceptionMapper())
      ..registerSingleton(dio)
      ..registerSingleton(SseReader(dio, const DioExceptionMapper()))
      ..registerSingleton(LocaleCubit(MemoryPreferencesStore()));
    addTearDown(dio.close);
    addTearDown(locator.reset);
    registerChatDependencies(locator);
    final source = _RecordingChatDataSource();
    locator
      ..unregister<ChatDataSource>()
      ..registerLazySingleton<ChatDataSource>(() => source);

    final router = GoRouter(
      initialLocation: AppRoutes.chatFor('chat 1'),
      routes: chatRoutes,
    );
    final localeCubit = locator<LocaleCubit>();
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
            builder: (context, child) => Scaffold(body: child),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(ChatPage), findsOneWidget);
    expect(source.fetched, ['chat 1']);
    expect(find.text('This chat no longer exists'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    router.dispose();
  });
}
