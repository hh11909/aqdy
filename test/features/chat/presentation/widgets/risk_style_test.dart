import 'package:aqdy/core/theme/app_risk_colors.dart';
import 'package:aqdy/core/theme/app_theme.dart';
import 'package:aqdy/features/chat/domain/entities/analysis.dart';
import 'package:aqdy/features/chat/presentation/widgets/risk_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, theme, expected) in [
    ('light', AppTheme.light(const Locale('en')), AppRiskColors.light),
    ('dark', AppTheme.dark(const Locale('ar')), AppRiskColors.dark),
  ]) {
    testWidgets('risk and severity colors come from AppRiskColors ($name)', (
      tester,
    ) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
        ),
      );

      for (final (level, pair) in [
        (RiskLevel.safe, expected.safe),
        (RiskLevel.caution, expected.caution),
        (RiskLevel.danger, expected.danger),
      ]) {
        final colors = riskColors(ctx, level);
        expect(colors.foreground, pair.foreground);
        expect(colors.container, pair.container);
      }
      for (final (severity, pair) in [
        (ClauseSeverity.low, expected.safe),
        (ClauseSeverity.medium, expected.caution),
        (ClauseSeverity.high, expected.danger),
      ]) {
        final colors = severityColors(ctx, severity);
        expect(colors.foreground, pair.foreground);
        expect(colors.container, pair.container);
      }
    });
  }
}
