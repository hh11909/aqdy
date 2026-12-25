import 'package:aqdy/core/locale/locale_cubit.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_markdown.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';
import '../../../../helpers/memory_preferences_store.dart';

Future<void> _pumpMarkdown(
  WidgetTester tester,
  String markdown, {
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
      home: Scaffold(
        body: SingleChildScrollView(child: ChatMarkdown(markdown)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _plainText(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.textSpan?.toPlainText() ?? text.data ?? '')
      .join('\n');
}

void main() {
  testWidgets('renders star bullets, italics and horizontal rules', (
    tester,
  ) async {
    await _pumpMarkdown(
      tester,
      '## Notes\n\n'
      '* first item\n'
      '* second item with *italic* text\n\n'
      '---\n\n'
      'After the rule.',
    );

    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.textContaining('first item'), findsOneWidget);
    expect(find.textContaining('second item with'), findsOneWidget);
    expect(find.textContaining('After the rule.'), findsOneWidget);

    final plain = _plainText(tester);
    expect(plain, isNot(contains('* first item')));
    expect(plain, isNot(contains('*italic*')));
    expect(plain, isNot(contains('---')));
  });

  testWidgets('renders Markdown tables instead of raw pipes', (tester) async {
    await _pumpMarkdown(
      tester,
      '| Term | Risk |\n'
      '| --- | --- |\n'
      '| Deposit | high |\n',
    );

    expect(find.byType(Table), findsOneWidget);
    expect(find.textContaining('Term'), findsOneWidget);
    expect(find.textContaining('Deposit'), findsOneWidget);
    expect(_plainText(tester), isNot(contains('| Term |')));
  });

  testWidgets('never loads Markdown images, shows alt text only', (
    tester,
  ) async {
    await _pumpMarkdown(
      tester,
      'Look:\n\n![Tracker pixel](https://example.com/pixel.png)\n\n'
      '![](https://example.com/other.png)',
    );

    expect(find.byType(Image), findsNothing);
    expect(find.byType(RawImage), findsNothing);
    expect(find.textContaining('Tracker pixel'), findsOneWidget);
    expect(_plainText(tester), isNot(contains('example.com')));
  });

  testWidgets('takes its direction from the Markdown content', (tester) async {
    await _pumpMarkdown(
      tester,
      '## ملخص\n\nهذا العقد **غير متوازن**.',
      language: 'en',
    );
    final arabic = find.textContaining('هذا العقد');
    expect(arabic, findsOneWidget);
    expect(Directionality.of(tester.element(arabic)), TextDirection.rtl);

    await _pumpMarkdown(
      tester,
      '## Summary\n\nThis contract is **one sided**.',
      language: 'ar',
    );
    final english = find.textContaining('This contract is');
    expect(english, findsOneWidget);
    expect(Directionality.of(tester.element(english)), TextDirection.ltr);
  });

  testWidgets('links are plain text, not tappable', (tester) async {
    await _pumpMarkdown(
      tester,
      'Read [the guide](https://example.com/guide) first.',
    );

    final body = tester.widget<MarkdownBody>(find.byType(MarkdownBody));
    expect(body.onTapLink, isNull);
    final theme = Theme.of(tester.element(find.byType(MarkdownBody)));
    expect(body.styleSheet!.a?.color, theme.colorScheme.onSurface);
    expect(body.styleSheet!.a?.decoration, isNot(TextDecoration.underline));
    expect(find.textContaining('the guide'), findsOneWidget);
    expect(_plainText(tester), isNot(contains('example.com')));
  });
}
