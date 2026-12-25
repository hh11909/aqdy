import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:material_ui/material_ui.dart';

final _strongChar = RegExp(
  r'[A-Za-z\u00C0-\u024F\u0370-\u058F\u1E00-\u1FFF'
  r'\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]',
);
final _rtlChar = RegExp(r'[\u0590-\u08FF\uFB1D-\uFDFF\uFE70-\uFEFF]');

/// Direction of the first strong character in [text], or null when [text] has
/// only neutral characters (digits, punctuation, emoji, ...).
TextDirection? textDirectionOf(String text) {
  final match = _strongChar.firstMatch(text);
  if (match == null) return null;
  return _rtlChar.hasMatch(match.group(0)!)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

/// Direction implied by the contract language, or null when unknown.
TextDirection? directionOfLanguage(ContractLanguage? language) =>
    switch (language) {
      ContractLanguage.arabic => TextDirection.rtl,
      ContractLanguage.english => TextDirection.ltr,
      null => null,
    };

/// Direction for a content block from its own text, falling back to the
/// contract language and then to [fallback].
TextDirection textDirectionFor(
  String text, {
  ContractLanguage? language,
  TextDirection? fallback,
}) =>
    textDirectionOf(text) ??
    directionOfLanguage(language) ??
    fallback ??
    TextDirection.ltr;

/// Wraps a content block (summary, clause text, Markdown, ...) in the
/// direction of its own content so it reads correctly in either app language.
/// Localized labels stay outside this widget and keep the app direction.
class DirectionalContent extends StatelessWidget {
  const DirectionalContent({
    super.key,
    required this.text,
    this.language,
    required this.child,
  });

  final String text;
  final ContractLanguage? language;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final direction = textDirectionFor(
      text,
      language: language,
      fallback: Directionality.of(context),
    );
    return Directionality(
      textDirection: direction,
      child: SizedBox(width: double.infinity, child: child),
    );
  }
}
