import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_error_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';
import '../../../../helpers/memory_preferences_store.dart';

Future<void> _pumpCard(
  WidgetTester tester,
  Widget card, {
  String language = 'en',
}) async {
  final localeCubit = LocaleCubit(
    MemoryPreferencesStore(),
    fallback: Locale(language),
  );
  addTearDown(localeCubit.close);
  await tester.pumpWidget(
    localizedApp(
      localeCubit: localeCubit,
      home: Scaffold(body: card),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('server waking up (502/503) has its own message', (tester) async {
    await _pumpCard(
      tester,
      const ChatErrorCard(code: ChatErrorCode.serviceUnavailable),
    );

    expect(
      find.text('The server is starting up. Try again in a moment'),
      findsOneWidget,
    );
  });

  testWidgets('Try again is shown only when a retry handler is given', (
    tester,
  ) async {
    var retries = 0;
    await _pumpCard(
      tester,
      ChatErrorCard(code: ChatErrorCode.network, onRetry: () => retries++),
    );

    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(retries, 1);

    await _pumpCard(tester, const ChatErrorCard(code: ChatErrorCode.network));
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('plan limit shows Upgrade instead of Try again', (tester) async {
    var upgrades = 0;
    await _pumpCard(
      tester,
      ChatErrorCard(
        code: ChatErrorCode.planLimitReached,
        onRetry: () {},
        onUpgrade: () => upgrades++,
      ),
    );

    expect(find.text('Try again'), findsNothing);
    await tester.tap(find.text('Upgrade'));
    await tester.pump();
    expect(upgrades, 1);
  });
}
