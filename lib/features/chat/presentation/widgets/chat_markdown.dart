import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/presentation/widgets/directional_content.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

/// Markdown renderer for the analysis explanation and follow-up answers.
///
/// Uses `flutter_markdown_plus` with its GitHub-flavored extension set (tables,
/// strikethrough, task lists) and styles it with the app theme.
class ChatMarkdown extends StatelessWidget {
  const ChatMarkdown(this.markdown, {super.key, this.language});

  final String markdown;

  /// Contract language when known, used only when the content itself has no
  /// strong directional characters.
  final ContractLanguage? language;

  @override
  Widget build(BuildContext context) {
    if (markdown.trim().isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurface,
      height: 1.45,
    );
    final headingStyle = theme.textTheme.titleMedium?.copyWith(
      color: colors.onSurface,
      fontWeight: FontWeight.w700,
    );
    final styleSheet = MarkdownStyleSheet(
      a: bodyStyle,
      p: bodyStyle,
      pPadding: EdgeInsets.zero,
      code: bodyStyle?.copyWith(
        fontFamily: 'monospace',
        fontSize: (bodyStyle.fontSize ?? 14) * 0.9,
        backgroundColor: colors.surfaceContainerHighest,
      ),
      h1: theme.textTheme.titleLarge?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      ),
      h1Padding: EdgeInsets.zero,
      h2: headingStyle,
      h2Padding: EdgeInsets.zero,
      h3: theme.textTheme.titleSmall?.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      ),
      h3Padding: EdgeInsets.zero,
      h4: bodyStyle?.copyWith(fontWeight: FontWeight.w700),
      h4Padding: EdgeInsets.zero,
      h5: bodyStyle?.copyWith(fontWeight: FontWeight.w700),
      h5Padding: EdgeInsets.zero,
      h6: bodyStyle?.copyWith(fontWeight: FontWeight.w700),
      h6Padding: EdgeInsets.zero,
      em: bodyStyle?.copyWith(fontStyle: FontStyle.italic),
      strong: bodyStyle?.copyWith(fontWeight: FontWeight.w700),
      del: bodyStyle?.copyWith(decoration: TextDecoration.lineThrough),
      blockquote: bodyStyle?.copyWith(color: colors.onSurfaceVariant),
      img: bodyStyle,
      checkbox: bodyStyle?.copyWith(color: colors.primary),
      blockSpacing: 10,
      listIndent: 20,
      listBullet: bodyStyle,
      listBulletPadding: const EdgeInsets.only(right: 6),
      tableHead: bodyStyle?.copyWith(fontWeight: FontWeight.w700),
      tableBody: bodyStyle,
      tableHeadAlign: TextAlign.start,
      tablePadding: const EdgeInsets.only(bottom: 8),
      tableBorder: TableBorder.all(color: colors.outlineVariant),
      tableColumnWidth: const IntrinsicColumnWidth(),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      tableCellsDecoration: const BoxDecoration(),
      blockquotePadding: const EdgeInsets.all(10),
      blockquoteDecoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: BorderDirectional(
          start: BorderSide(color: colors.outlineVariant, width: 4),
        ),
      ),
      codeblockPadding: const EdgeInsets.all(10),
      codeblockDecoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      tableHeadCellsDecoration: BoxDecoration(
        color: colors.surfaceContainerLow,
      ),
      textScaler: MediaQuery.textScalerOf(context),
    );

    return DirectionalContent(
      text: markdown,
      language: language,
      child: MarkdownBody(
        data: markdown,
        styleSheet: styleSheet,
        imageBuilder: (uri, title, alt) {
          final label = alt?.trim() ?? '';
          if (label.isEmpty) return const SizedBox.shrink();
          return Text(
            label,
            style: bodyStyle?.copyWith(
              color: colors.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          );
        },
      ),
    );
  }
}
