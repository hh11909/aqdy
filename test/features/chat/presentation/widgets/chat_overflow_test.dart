import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_empty_state.dart';
import 'package:aqdy/features/chat/presentation/widgets/clause_card.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';
import '../../../../helpers/memory_preferences_store.dart';

const _longClause = FlaggedClause(
  title: 'Immediate eviction and forfeiture of deposit',
  quote:
      'The landlord may terminate the tenancy immediately on any late payment '
      'without notice and keep the full deposit.',
  issue:
      'There is no cure period and the penalty is disproportionate to the '
      'delay.',
  suggestion:
      'Termination requires written notice and a 30-day cure period; any '
      'retained amount must match proven losses.',
  severity: ClauseSeverity.high,
  category: ClauseCategory.penalty,
);

Future<void> _pumpAtNarrowWidth(
  WidgetTester tester, {
  required String language,
  required Widget child,
}) async {
  tester.view.physicalSize = const Size(320, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = 1.5;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final localeCubit = LocaleCubit(
    MemoryPreferencesStore(),
    fallback: Locale(language),
  );
  addTearDown(localeCubit.close);
  await tester.pumpWidget(
    localizedApp(
      localeCubit: localeCubit,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets('clause card fits at 320px and 1.5x text ($language)', (
      tester,
    ) async {
      await _pumpAtNarrowWidth(
        tester,
        language: language,
        child: const ClauseCard(clause: _longClause),
      );

      expect(tester.takeException(), isNull);
      final rect = tester.getRect(find.byType(ClauseCard));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
    });

    testWidgets('suggestion chips fit at 320px and 1.5x text ($language)', (
      tester,
    ) async {
      await _pumpAtNarrowWidth(
        tester,
        language: language,
        child: ChatEmptyState(onSuggestionTap: (_) {}),
      );

      expect(tester.takeException(), isNull);
      final chips = find.byType(ActionChip);
      expect(chips, findsNWidgets(2));
      for (var i = 0; i < 2; i++) {
        final rect = tester.getRect(chips.at(i));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
        final labelText = tester.widget<Text>(
          find.descendant(of: chips.at(i), matching: find.byType(Text)),
        );
        expect(labelText.data, isNotEmpty);
        final label = tester.renderObject<RenderParagraph>(
          find.descendant(of: chips.at(i), matching: find.byType(RichText)),
        );
        expect(label.maxLines, isNull);
        expect(label.didExceedMaxLines, isFalse);
        expect(
          label.size.height,
          greaterThan(label.preferredLineHeight * 1.5),
          reason: 'the chip label should wrap instead of being cut',
        );
      }
    });
  }
}
