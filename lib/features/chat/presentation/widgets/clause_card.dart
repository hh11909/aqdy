import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/l10n/generated/chat_l10n_extension.dart';
import 'package:aqdy/features/chat/presentation/chat_messages.dart';
import 'package:aqdy/features/chat/presentation/widgets/directional_content.dart';
import 'package:aqdy/features/chat/presentation/widgets/risk_style.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One flagged clause card: severity pill, title, current-text box, issue,
/// suggested-text box, category tag and Copy suggestion action.
class ClauseCard extends StatelessWidget {
  const ClauseCard({super.key, required this.clause, this.language});

  final FlaggedClause clause;

  /// Language the analysis free text is written in, when known.
  final ContractLanguage? language;

  Future<void> _copySuggestion(BuildContext context) async {
    final l10n = context.chatL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: clause.suggestion));
    messenger?.showSnackBar(SnackBar(content: Text(l10n.suggestionCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.chatL10n;
    final severity = severityColors(context, clause.severity);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChatPill(
            label: l10n.clauseSeverityLabel(clause.severity),
            foreground: severity.foreground,
            container: severity.container,
          ),
          const SizedBox(height: 10),
          DirectionalContent(
            text: clause.title,
            language: language,
            child: Text(
              clause.title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _QuoteBox(
            label: l10n.clauseCurrentText,
            text: clause.quote,
            language: language,
            background: colors.errorContainer,
            border: colors.error.withValues(alpha: 0.25),
            labelColor: colors.error,
            textColor: colors.onSurface,
          ),
          const SizedBox(height: 10),
          DirectionalContent(
            text: clause.issue,
            language: language,
            child: Text(
              clause.issue,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _QuoteBox(
            label: l10n.clauseSuggested,
            text: clause.suggestion,
            language: language,
            background: colors.primary.withValues(alpha: 0.08),
            border: colors.primary.withValues(alpha: 0.25),
            labelColor: colors.primary,
            textColor: colors.onSurface,
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Text(
                  l10n.clauseCategoryLabel(clause.category),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _copySuggestion(context),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text(l10n.copySuggestion),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuoteBox extends StatelessWidget {
  const _QuoteBox({
    required this.label,
    required this.text,
    this.language,
    required this.background,
    required this.border,
    required this.labelColor,
    required this.textColor,
  });

  final String label;
  final String text;
  final ContractLanguage? language;
  final Color background;
  final Color border;
  final Color labelColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: labelColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          DirectionalContent(
            text: text,
            language: language,
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: textColor,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
