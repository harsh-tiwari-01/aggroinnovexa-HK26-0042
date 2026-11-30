import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Visual styling metadata for sentence-level analysis indicators.
class IndicatorStyle {
  final String label;
  final Color color;
  final IconData icon;

  const IndicatorStyle(this.label, this.color, this.icon);

  static IndicatorStyle fromCode(String code) {
    return switch (code) {
      'ai_like' => const IndicatorStyle(
          'Potentially AI-like',
          AppTheme.aiLikeColor,
          Icons.auto_awesome_outlined,
        ),
      'high_similarity' => const IndicatorStyle(
          'High Similarity',
          AppTheme.highSimilarityColor,
          Icons.content_copy_outlined,
        ),
      'needs_manual_review' => const IndicatorStyle(
          'Needs Manual Review',
          AppTheme.manualReviewColor,
          Icons.rate_review_outlined,
        ),
      _ => const IndicatorStyle(
          'Human-like',
          AppTheme.humanLikeColor,
          Icons.verified_user_outlined,
        ),
    };
  }
}

class IndicatorBadge extends StatelessWidget {
  final String indicator;

  const IndicatorBadge({super.key, required this.indicator});

  @override
  Widget build(BuildContext context) {
    final style = IndicatorStyle.fromCode(indicator);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 14, color: style.color),
          const SizedBox(width: 5),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: style.color,
            ),
          ),
        ],
      ),
    );
  }
}
