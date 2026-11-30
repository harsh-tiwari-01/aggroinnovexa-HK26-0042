import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/analysis_model.dart';
import '../widgets/indicator_badge.dart';

class SentenceAnalysisScreen extends StatefulWidget {
  final AnalysisResultModel result;

  const SentenceAnalysisScreen({super.key, required this.result});

  @override
  State<SentenceAnalysisScreen> createState() => _SentenceAnalysisScreenState();
}

class _SentenceAnalysisScreenState extends State<SentenceAnalysisScreen> {
  String _filter = 'all';
  SentenceAnalysisModel? _selected;

  @override
  void initState() {
    super.initState();
    if (widget.result.sentences.isNotEmpty) {
      _selected = widget.result.sentences.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentences = widget.result.sentences;
    final filtered = _filter == 'all'
        ? sentences
        : sentences.where((s) => s.indicator == _filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sentence-Level Analysis',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text('All (${sentences.length})'),
                selected: _filter == 'all',
                onSelected: (_) => setState(() => _filter = 'all'),
              ),
              ChoiceChip(
                label: const Text('Potentially AI-like'),
                selected: _filter == 'ai_like',
                onSelected: (_) => setState(() => _filter = 'ai_like'),
              ),
              ChoiceChip(
                label: const Text('Human-like'),
                selected: _filter == 'human_like',
                onSelected: (_) => setState(() => _filter = 'human_like'),
              ),
              ChoiceChip(
                label: const Text('High Similarity'),
                selected: _filter == 'high_similarity',
                onSelected: (_) => setState(() => _filter = 'high_similarity'),
              ),
              ChoiceChip(
                label: const Text('Needs Manual Review'),
                selected: _filter == 'needs_manual_review',
                onSelected: (_) =>
                    setState(() => _filter = 'needs_manual_review'),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Highlighted document flow
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Highlighted Document View (tap a sentence to inspect)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 4,
                    runSpacing: 6,
                    children: filtered.map((s) {
                      final style = IndicatorStyle.fromCode(s.indicator);
                      final isSelected = _selected?.index == s.index;
                      return InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => setState(() => _selected = s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: style.color.withValues(
                              alpha: isSelected ? 0.28 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(6),
                            border: isSelected
                                ? Border.all(color: style.color, width: 1.5)
                                : null,
                          ),
                          child: Text(
                            s.text,
                            style: const TextStyle(height: 1.5, fontSize: 15),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (_selected != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Sentence #${_selected!.index + 1} Details',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        IndicatorBadge(indicator: _selected!.indicator),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(_selected!.text),
                    const SizedBox(height: 10),
                    Text(
                      'Explanation: ${_selected!.explanation}',
                      style: TextStyle(color: Colors.blueGrey.shade800),
                    ),
                    if (_selected!.matchedSource != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Matched Source: ${_selected!.matchedSource}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                    if (_selected!.matchedText != null) ...[
                      const SizedBox(height: 4),
                      Text('Matched Passage: "${_selected!.matchedText}"'),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),

          ...filtered.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Sentence #${s.index + 1}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        IndicatorBadge(indicator: s.indicator),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(s.text),
                    const SizedBox(height: 6),
                    Text(
                      s.explanation,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.blueGrey.shade700,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
