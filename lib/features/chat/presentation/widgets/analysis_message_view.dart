import 'package:aqdy/core/l10n/generated/shared_l10n_extension.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/l10n/generated/chat_l10n_extension.dart';
import 'package:aqdy/features/chat/presentation/chat_messages.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_error_card.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_markdown.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_meta.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_skeleton.dart';
import 'package:aqdy/features/chat/presentation/widgets/clause_card.dart';
import 'package:aqdy/features/chat/presentation/widgets/directional_content.dart';
import 'package:aqdy/features/chat/presentation/widgets/risk_style.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Assistant answer carrying a full contract analysis, with skeleton blocks
/// for the parts that have not streamed in yet.
class AnalysisMessageView extends StatelessWidget {
  const AnalysisMessageView(this.message, {super.key});

  final AnalysisMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.chatL10n;
    final shared = context.sharedL10n;
    final risk = message.draft.risk;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MessageMeta(
          sender: l10n.assistantName,
          time: relativeChatTime(
            context,
            time: message.createdAt,
            justNow: shared.timeJustNow,
            minutesAgo: shared.timeMinutesAgo,
            hoursAgo: shared.timeHoursAgo,
            daysAgo: shared.timeDaysAgo,
            localeName: shared.localeName,
          ),
        ),
        const SizedBox(height: 6),
        if (message.loadFailed)
          const ChatErrorCard(code: ChatErrorCode.aiFailed)
        else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: risk == null
                ? const _AnalysisSkeleton()
                : _AnalysisBody(message: message, risk: risk),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.disclaimer,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }
}

class _AnalysisBody extends StatelessWidget {
  const _AnalysisBody({required this.message, required this.risk});

  final AnalysisMessage message;
  final AnalysisRisk risk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.chatL10n;
    final draft = message.draft;
    final keyDates = draft.keyDates;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RiskBanner(level: risk.riskLevel),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StatTile(
                  label: l10n.riskLevelTile,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ChatPill(
                      label: l10n.riskLevelLabel(risk.riskLevel),
                      foreground: riskColors(
                        context,
                        risk.riskLevel,
                      ).foreground,
                      container: riskColors(context, risk.riskLevel).container,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: l10n.balanceTile,
                  child: _BalanceValue(risk: risk),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionTitle(l10n.summaryTitle),
        const SizedBox(height: 6),
        DirectionalContent(
          text: risk.summary,
          language: risk.contractLanguage,
          child: Text(
            risk.summary,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
              height: 1.45,
            ),
          ),
        ),
        if (risk.parties.isNotEmpty) ...[
          const SizedBox(height: 16),
          _SectionTitle(l10n.partiesTitle),
          const SizedBox(height: 8),
          _PartiesList(parties: risk.parties, language: risk.contractLanguage),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: _SectionTitle(l10n.flaggedClausesTitle)),
            if (draft.clausesComplete)
              ChatPill(
                label: l10n.flaggedCount(draft.clauses.length),
                foreground: colors.primary,
                container: colors.primary.withValues(alpha: 0.10),
              )
            else
              const ChatSkeletonBox(width: 64, height: 22, radius: 999),
          ],
        ),
        const SizedBox(height: 10),
        for (final clause in draft.clauses)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 10),
            child: ClauseCard(clause: clause, language: risk.contractLanguage),
          ),
        if (!draft.clausesComplete) const _ClauseSkeleton(),
        if (keyDates == null) ...[
          const SizedBox(height: 8),
          _SectionTitle(l10n.keyDatesTitle),
          const SizedBox(height: 8),
          const _KeyDatesSkeleton(),
        ] else if (keyDates.isNotEmpty) ...[
          const SizedBox(height: 8),
          _SectionTitle(l10n.keyDatesTitle),
          const SizedBox(height: 8),
          _KeyDatesList(keyDates: keyDates, language: risk.contractLanguage),
        ],
        if (draft.explanationMd.isNotEmpty) ...[
          const SizedBox(height: 18),
          ChatMarkdown(draft.explanationMd, language: risk.contractLanguage),
        ] else if (!message.isComplete) ...[
          const SizedBox(height: 18),
          const ChatSkeletonLines(lines: 4),
        ],
      ],
    );
  }
}

class _AnalysisSkeleton extends StatelessWidget {
  const _AnalysisSkeleton();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.chatL10n.analysisWaitHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        const ChatSkeletonBox(height: 52, radius: 14),
        const SizedBox(height: 12),
        const Row(
          children: [
            Expanded(child: ChatSkeletonBox(height: 88, radius: 12)),
            SizedBox(width: 10),
            Expanded(child: ChatSkeletonBox(height: 88, radius: 12)),
          ],
        ),
        const SizedBox(height: 18),
        const ChatSkeletonBox(width: 120, height: 16),
        const SizedBox(height: 10),
        const ChatSkeletonLines(lines: 3),
        const SizedBox(height: 18),
        const ChatSkeletonBox(width: 140, height: 16),
        const SizedBox(height: 10),
        const _ClauseSkeleton(),
        const SizedBox(height: 16),
        const ChatSkeletonBox(width: 100, height: 16),
        const SizedBox(height: 10),
        const _KeyDatesSkeleton(),
        const SizedBox(height: 18),
        const ChatSkeletonLines(lines: 4),
      ],
    );
  }
}

class _RiskBanner extends StatelessWidget {
  const _RiskBanner({required this.level});

  final RiskLevel level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.chatL10n;
    final palette = riskColors(context, level);
    final icon = switch (level) {
      RiskLevel.safe => Icons.shield_outlined,
      RiskLevel.caution => Icons.warning_amber_rounded,
      RiskLevel.danger => Icons.report_problem_outlined,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: palette.container,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: palette.foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.riskLevelLabel(level),
              style: theme.textTheme.titleMedium?.copyWith(
                color: palette.foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _BalanceValue extends StatelessWidget {
  const _BalanceValue({required this.risk});

  final AnalysisRisk risk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.chatL10n;
    final value = risk.favoredRole ?? l10n.balanceBalanced;
    final reason = risk.partyBalance.reason;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        DirectionalContent(
          text: value,
          language: risk.contractLanguage,
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (reason.isNotEmpty) ...[
          const SizedBox(height: 4),
          DirectionalContent(
            text: reason,
            language: risk.contractLanguage,
            child: Text(
              reason,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _PartiesList extends StatelessWidget {
  const _PartiesList({required this.parties, this.language});

  final List<Party> parties;
  final ContractLanguage? language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < parties.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          DirectionalContent(
            text: parties[i].role,
            language: language,
            child: Text(
              parties[i].role,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (parties[i].description.isNotEmpty) ...[
            const SizedBox(height: 2),
            DirectionalContent(
              text: parties[i].description,
              language: language,
              child: Text(
                parties[i].description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _ClauseSkeleton extends StatelessWidget {
  const _ClauseSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChatSkeletonBox(width: 62, height: 22, radius: 999),
          SizedBox(height: 10),
          ChatSkeletonBox(width: 180, height: 16),
          SizedBox(height: 10),
          ChatSkeletonBox(height: 68, radius: 12),
          SizedBox(height: 10),
          ChatSkeletonLines(lines: 2, lineHeight: 10),
          SizedBox(height: 10),
          ChatSkeletonBox(height: 62, radius: 12),
        ],
      ),
    );
  }
}

class _KeyDatesList extends StatelessWidget {
  const _KeyDatesList({required this.keyDates, this.language});

  final List<KeyDate> keyDates;
  final ContractLanguage? language;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < keyDates.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _KeyDateRow(date: keyDates[i], language: language),
        ],
      ],
    );
  }
}

class _KeyDateRow extends StatelessWidget {
  const _KeyDateRow({required this.date, this.language});

  final KeyDate date;
  final ContractLanguage? language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = context.chatL10n;
    final parsed = DateTime.tryParse(date.date);
    final dateText = parsed == null
        ? date.date
        : DateFormat.yMMMd(context.sharedL10n.localeName).format(parsed);

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.event_outlined, size: 18, color: colors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DirectionalContent(
                  text: date.label,
                  language: language,
                  child: Text(
                    date.label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.keyDateKindLabel(date.kind),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            dateText,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyDatesSkeleton extends StatelessWidget {
  const _KeyDatesSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        ChatSkeletonBox(height: 56, radius: 12),
        SizedBox(height: 8),
        ChatSkeletonBox(height: 56, radius: 12),
      ],
    );
  }
}
