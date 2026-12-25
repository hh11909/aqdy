import 'package:aqdy/core/config/app_config.dart';
import 'package:aqdy/core/error/failure_mapper.dart';
import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/core/network/dio_exception_mapper.dart';
import 'package:aqdy/core/network/sse_reader.dart';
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
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

/// Registers the chat feature. Called from bootstrap.dart after the core
/// dependencies once the composition-root proposal is accepted.
void registerChatDependencies(GetIt getIt) {
  getIt
    ..registerLazySingleton<ChatDataSource>(() {
      if (!getIt<AppConfig>().hasBackend) return FakeChatDataSource();
      final api = _apiChatDataSource(getIt);
      final cache = _jsonCache(getIt);
      return cache == null ? api : CachedChatDataSource(api, cache);
    })
    ..registerLazySingleton<ChatPrefetch>(() {
      final cache = _jsonCache(getIt);
      final source = getIt<AppConfig>().hasBackend
          ? _apiChatDataSource(getIt)
          : FakeChatDataSource();
      return ChatPrefetch(source, cache);
    })
    ..registerLazySingleton<ChatRepository>(
      () => ChatRepositoryImpl(
        getIt(),
        const FailureMapper(),
        cache: _jsonCache(getIt),
      ),
    )
    ..registerLazySingleton<AttachmentPicker>(
      () => const FilePickerAttachmentPicker(),
    )
    ..registerLazySingleton<PdfFileSaver>(() => const FilePickerPdfSaver())
    ..registerFactory(
      () => ChatCubit(
        getIt(),
        getIt(),
        releaseTemporaryFiles: getIt<AttachmentPicker>().clearTemporaryFiles,
      ),
    );
}

JsonCache? _jsonCache(GetIt getIt) =>
    getIt.isRegistered<JsonCache>() ? getIt<JsonCache>() : null;

ApiChatDataSource _apiChatDataSource(GetIt getIt) => ApiChatDataSource(
  getIt<Dio>(),
  getIt<SseReader>(),
  getIt<DioExceptionMapper>(),
  languageCode: () => getIt<LocaleCubit>().state.languageCode,
);
