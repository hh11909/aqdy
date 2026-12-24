import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/pages/chat_page.dart';
import 'package:aqdy/shared/widgets/app_shell.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../../helpers/memory_preferences_store.dart';
import 'fakes.dart';

/// Pumps [ChatPage] inside the app shell with a real [ChatCubit] over
/// [repository], in [language]. Returns the cubit.
Future<ChatCubit> pumpChat(
  WidgetTester tester,
  FakeChatRepository repository, {
  String language = 'en',
  EdgeInsets viewInsets = EdgeInsets.zero,
  FakeAttachmentPicker? attachmentPicker,
  FakePdfFileSaver? pdfFileSaver,
}) async {
  final picker = attachmentPicker ?? FakeAttachmentPicker();
  final saver = pdfFileSaver ?? FakePdfFileSaver();
  final localeCubit = LocaleCubit(
    MemoryPreferencesStore(),
    fallback: Locale(language),
  );
  addTearDown(localeCubit.close);
  final cubit = ChatCubit(
    repository,
    saver,
    now: () => DateTime(2026, 12, 18, 10, 42),
    releaseTemporaryFiles: picker.clearTemporaryFiles,
  );
  addTearDown(cubit.close);

  final page = BlocProvider.value(
    value: cubit,
    child: AppShell(child: ChatPage(attachmentPicker: picker)),
  );
  final home = viewInsets == EdgeInsets.zero
      ? page
      : MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            viewInsets: viewInsets,
          ),
          child: page,
        );

  await tester.pumpWidget(localizedApp(localeCubit: localeCubit, home: home));
  await tester.pump();
  return cubit;
}
