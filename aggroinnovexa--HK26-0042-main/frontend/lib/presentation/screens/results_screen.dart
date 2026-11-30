import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/file_download.dart';
import '../../data/models/analysis_model.dart';
import '../providers/analysis_provider.dart';
import '../widgets/indicator_badge.dart';
import '../widgets/score_charts.dart';
import 'sentence_analysis_screen.dart';

class ResultsScreen extends StatelessWidget {
  final AnalysisResultModel result;

  const ResultsScreen({super.key, required this.result});

  Future<void> _export(BuildContext context, String format) async {
    final provider = context.read<AnalysisProvider>();
    final bytes = await provider.exportReport(result.id, format: format);
    if (bytes == null) {
      if (context.mounted && provider.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.error!)),
        );
      }
      return;
    }
    final filename = 'textnexa_report_${result.id}.$format';
    final msg = await saveExportedBytes(bytes, filename);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExporting = context.watch<AnalysisProvider>().isExporting;
    final aiPct = result.aiProbability != null ? result.aiProbability! * 100 : null;
    final humanPct =
        result.humanProbability != null ? result.humanProbability! * 100 : null;
    final simPct = result.similarityScore;
    final origPct = result.originalityScore;
    final signals = result.aiSignals;
    final writing = result.writingMetrics;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          result.title,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          PopupMenuButton<String>(
            enabled: !isExporting,
            icon: isExporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
            tooltip: 'Export report',
            onSelected: (fmt) => _export(context, fmt),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'pdf', child: Text('Export PDF Report')),
              PopupMenuItem(value: 'json', child: Text('Export JSON Data')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Probabilistic disclaimer banner
          Card(
            color: const Color(0xFFFFFBEB),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.amber.shade300),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Colors.amber.shade900),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      result.disclaimer,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Metadata & Summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      Chip(label: Text('Mode: ${result.analysisType}')),
                      Chip(label: Text('${result.wordCount} words')),
                      Chip(label: Text('${result.sentenceCount} sentences')),
                      Chip(
                        label: Text(
                          DateFormat.yMMMd()
                              .add_Hm()
                              .format(result.createdAt.toLocal()),
                        ),
                      ),
                    ],
                  ),
                  if (result.summary != null && result.summary!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Analysis Summary',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(result.summary!),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Charts row (AI & Plagiarism)
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth > 720;
              final cards = <Widget>[];

              if (result.analysisType != 'plagiarism') {
                if (aiPct != null && humanPct != null) {
                  cards.add(
                    ProportionDonutChart(
                      title: 'AI Content Indicator',
                      primaryLabel: 'AI-like',
                      primaryPercent: aiPct,
                      primaryColor: AppTheme.aiLikeColor,
                      secondaryLabel: 'Human-like',
                      secondaryPercent: humanPct,
                      secondaryColor: AppTheme.humanLikeColor,
                      centerText: '${aiPct.toStringAsFixed(0)}% AI',
                      subtitle:
                          'Confidence: ${(result.aiConfidence ?? 'medium').toUpperCase()} • Probabilistic estimate, not proof.',
                    ),
                  );
                } else {
                  cards.add(
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI Classifier Unavailable',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              signals?.modelStatus ??
                                  'Pretrained AI classifier weights could not be loaded. Linguistic signals are shown below without fabricated predictions.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }
              }

              if (simPct != null && origPct != null) {
                cards.add(
                  ProportionDonutChart(
                    title: 'Internal Similarity vs. Originality',
                    primaryLabel: 'Similarity',
                    primaryPercent: simPct,
                    primaryColor: AppTheme.highSimilarityColor,
                    secondaryLabel: 'Originality',
                    secondaryPercent: origPct,
                    secondaryColor: AppTheme.teal,
                    centerText: '${origPct.toStringAsFixed(0)}%',
                    subtitle:
                        'Compared strictly against indexed internal database documents.',
                  ),
                );
              }

              if (cards.isEmpty) return const SizedBox.shrink();
              if (!twoCols || cards.length == 1) {
                return Column(
                  children: cards
                      .map((c) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: c,
                          ))
                      .toList(),
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Sentence-Level Analysis Launcher
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: AppTheme.teal.withValues(alpha: 0.12),
                child: const Icon(Icons.segment, color: AppTheme.teal),
              ),
              title: const Text(
                'Sentence-Level Analysis',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Inspect ${result.sentences.length} highlighted sentences with per-sentence indicators and explanations.',
              ),
              trailing: FilledButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SentenceAnalysisScreen(result: result),
                    ),
                  );
                },
                child: const Text('Inspect Sentences'),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Potential Plagiarism Matches
          if (result.analysisType != 'ai_detection') ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Similarity & Potential Plagiarism Matches (${result.plagiarismMatches.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Scope: Internal database similarity only. External web crawling is not performed.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.blueGrey),
                    ),
                    const SizedBox(height: 12),
                    if (result.plagiarismMatches.isEmpty)
                      const Text(
                        'No matching passages were found in the indexed reference database.',
                      )
                    else
                      ...result.plagiarismMatches.map(
                        (m) => Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.surfacePaper,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Sentence #${m.sentenceIndex + 1} • ${m.sourceTitle}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  IndicatorBadge(
                                    indicator: m.matchType == 'exact_or_near_exact'
                                        ? 'high_similarity'
                                        : 'needs_manual_review',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text('Submitted: "${m.submittedSentence}"'),
                              const SizedBox(height: 6),
                              Text(
                                'Matched: "${m.matchedSentence}"',
                                style: TextStyle(color: Colors.blueGrey.shade800),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'TF-IDF: ${m.tfidfSimilarity.toStringAsFixed(1)}% • Semantic: ${m.semanticSimilarity.toStringAsFixed(1)}% • ${m.explanation}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Linguistic & AI Signals
          if (signals != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Linguistic & Statistical Signals',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        _MetricPill(
                          label: 'Avg Sentence Length',
                          value: '${signals.avgSentenceLength} words',
                        ),
                        _MetricPill(
                          label: 'Length Std Dev',
                          value: '${signals.sentenceLengthStd}',
                        ),
                        _MetricPill(
                          label: 'Burstiness',
                          value: '${signals.burstiness}',
                        ),
                        _MetricPill(
                          label: 'Vocab Diversity',
                          value: '${(signals.vocabularyDiversity * 100).toStringAsFixed(1)}%',
                        ),
                        _MetricPill(
                          label: 'Word Entropy',
                          value: '${signals.wordFrequencyEntropy}',
                        ),
                        _MetricPill(
                          label: 'Perplexity',
                          value: signals.perplexity != null
                              ? '${signals.perplexity}'
                              : 'Unavailable',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Writing Quality Indicators
          if (writing != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Writing Quality & Readability',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        _MetricPill(
                          label: 'Flesch Reading Ease',
                          value:
                              '${writing.fleschReadingEase} (${writing.readabilityLabel})',
                        ),
                        _MetricPill(
                          label: 'Grade Level',
                          value: '${writing.fleschKincaidGrade}',
                        ),
                        _MetricPill(
                          label: 'Vocab Diversity',
                          value:
                              '${(writing.vocabularyDiversity * 100).toStringAsFixed(1)}%',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Grammar & Style Notes',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    ...writing.grammarSuggestions.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $s'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Recommendations',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    ...writing.recommendations.map(
                      (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $r'),
                      ),
                    ),
                    if (writing.llmAvailable && writing.llmFeedback != null) ...[
                      const Divider(height: 24),
                      const Text(
                        'AI Writing Coach Feedback (Groq)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(writing.llmFeedback!),
                      const SizedBox(height: 6),
                      ...writing.llmSuggestions.map((s) => Text('• $s')),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Limitations
          if (result.limitations.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Known Limitations',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                    ),
                    const SizedBox(height: 8),
                    ...result.limitations.map(
                      (l) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $l'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;

  const _MetricPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfacePaper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade600),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
