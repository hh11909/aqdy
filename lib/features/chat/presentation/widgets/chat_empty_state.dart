import 'package:aqdy/core/theme/app_brand_colors.dart';
import 'package:aqdy/features/chat/l10n/generated/chat_l10n_extension.dart';
import 'package:material_ui/material_ui.dart';

/// F1: greeting, one-line subtitle and suggestion chips shown while the chat
/// has no messages. Tapping a chip fills the composer; it never sends.
class ChatEmptyState extends StatelessWidget {
  const ChatEmptyState({super.key, required this.onSuggestionTap});

  final ValueChanged<String> onSuggestionTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.chatL10n;
    final suggestions = [
      l10n.suggestionHiddenClauses,
      l10n.suggestionAuditLease,
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 24,
          vertical: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _GradientGreeting(text: l10n.emptyGreeting),
            const SizedBox(height: 12),
            Text(
              l10n.emptySubtitle,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final suggestion in suggestions)
                  ActionChip(
                    label: Builder(
                      builder: (context) => DefaultTextStyle(
                        style: DefaultTextStyle.of(context).style,
                        softWrap: true,
                        overflow: TextOverflow.clip,
                        child: Text(suggestion),
                      ),
                    ),
                    onPressed: () => onSuggestionTap(suggestion),
                    backgroundColor: colors.surface,
                    side: BorderSide(color: colors.outlineVariant),
                    shape: const StadiumBorder(),
                    labelStyle: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GradientGreeting extends StatelessWidget {
  const _GradientGreeting({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final brand = theme.extension<AppBrandColors>() ?? AppBrandColors.brand;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final paintDirection = isRtl ? TextDirection.rtl : TextDirection.ltr;
    final source = brand.gradient;
    final resolved = LinearGradient(
      begin: source.begin.resolve(paintDirection),
      end: source.end.resolve(paintDirection),
      colors: source.colors,
      stops: source.stops,
      tileMode: source.tileMode,
    );

    return ShaderMask(
      shaderCallback: (bounds) => resolved.createShader(bounds),
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        style: theme.textTheme.displaySmall?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
