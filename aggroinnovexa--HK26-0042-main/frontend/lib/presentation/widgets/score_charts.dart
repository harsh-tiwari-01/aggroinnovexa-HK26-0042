import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Donut gauge comparing two complementary proportions (e.g. AI vs Human or Similarity vs Originality).
class ProportionDonutChart extends StatelessWidget {
  final String title;
  final String primaryLabel;
  final double primaryPercent;
  final Color primaryColor;
  final String secondaryLabel;
  final double secondaryPercent;
  final Color secondaryColor;
  final String centerText;
  final String subtitle;

  const ProportionDonutChart({
    super.key,
    required this.title,
    required this.primaryLabel,
    required this.primaryPercent,
    required this.primaryColor,
    required this.secondaryLabel,
    required this.secondaryPercent,
    required this.secondaryColor,
    required this.centerText,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final clampedPrimary = primaryPercent.clamp(0.0, 100.0);
    final clampedSecondary = secondaryPercent.clamp(0.0, 100.0);
    final hasNonZero = clampedPrimary > 0 || clampedSecondary > 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 44,
                      sections: hasNonZero
                          ? [
                              PieChartSectionData(
                                value: clampedPrimary,
                                color: primaryColor,
                                radius: 22,
                                showTitle: false,
                              ),
                              PieChartSectionData(
                                value: clampedSecondary,
                                color: secondaryColor,
                                radius: 22,
                                showTitle: false,
                              ),
                            ]
                          : [
                              PieChartSectionData(
                                value: 100,
                                color: Colors.grey.shade300,
                                radius: 22,
                                showTitle: false,
                              ),
                            ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        centerText,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _LegendDot(
                  color: primaryColor,
                  label: '$primaryLabel (${clampedPrimary.toStringAsFixed(1)}%)',
                ),
                _LegendDot(
                  color: secondaryColor,
                  label:
                      '$secondaryLabel (${clampedSecondary.toStringAsFixed(1)}%)',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.blueGrey.shade600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
