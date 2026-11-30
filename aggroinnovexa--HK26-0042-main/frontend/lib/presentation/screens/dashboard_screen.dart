import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../providers/analysis_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/stat_card.dart';
import 'results_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onQuickAnalyze;

  const DashboardScreen({super.key, required this.onQuickAnalyze});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardProvider>().loadStats();
    });
  }

  Future<void> _openReport(int analysisId) async {
    final analysisProvider = context.read<AnalysisProvider>();
    final result = await analysisProvider.fetchAnalysis(analysisId);
    if (result != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ResultsScreen(result: result)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final dash = context.watch<DashboardProvider>();
    final stats = dash.stats;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            if (user != null)
              Text(
                'Welcome, ${user.fullName}',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.blueGrey),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh statistics',
            onPressed: dash.isLoading ? null : () => dash.loadStats(),
            icon: const Icon(Icons.refresh),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: widget.onQuickAnalyze,
              icon: const Icon(Icons.add_chart),
              label: const Text('Quick Analysis'),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => dash.loadStats(),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (dash.error != null)
              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    dash.error!,
                    style: TextStyle(color: Colors.red.shade800),
                  ),
                ),
              ),
            if (dash.isLoading && stats == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth > 900
                      ? 4
                      : (constraints.maxWidth > 540 ? 2 : 1);
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: crossAxisCount == 1 ? 2.4 : 1.45,
                    children: [
                      StatCard(
                        label: 'Total Analyses',
                        value: '${stats?.totalAnalyses ?? 0}',
                        subtitle:
                            '${stats?.fullAnalysisCount ?? 0} full reports run',
                        icon: Icons.analytics_outlined,
                      ),
                      StatCard(
                        label: 'Documents Uploaded',
                        value: '${stats?.totalDocuments ?? 0}',
                        subtitle:
                            '${stats?.totalReferenceDocuments ?? 0} reference docs indexed',
                        icon: Icons.description_outlined,
                        accentColor: AppTheme.ink,
                      ),
                      StatCard(
                        label: 'AI Detection Runs',
                        value: '${stats?.aiDetectionCount ?? 0}',
                        subtitle: stats?.avgAiProbability != null
                            ? 'Avg AI indicator: ${(stats!.avgAiProbability! * 100).toStringAsFixed(1)}%'
                            : 'Probabilistic indicator',
                        icon: Icons.auto_awesome_outlined,
                        accentColor: AppTheme.aiLikeColor,
                      ),
                      StatCard(
                        label: 'Plagiarism Checks',
                        value: '${stats?.plagiarismCount ?? 0}',
                        subtitle: stats?.avgSimilarityScore != null
                            ? 'Avg internal similarity: ${stats!.avgSimilarityScore!.toStringAsFixed(1)}%'
                            : 'Internal corpus comparison',
                        icon: Icons.plagiarism_outlined,
                        accentColor: AppTheme.manualReviewColor,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Reports',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (stats == null || stats.recentAnalyses.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.article_outlined,
                          size: 42,
                          color: Colors.blueGrey,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No analyses yet. Start your first content check to view detailed reports.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: widget.onQuickAnalyze,
                          child: const Text('Analyze Text Now'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...stats.recentAnalyses.map(
                  (item) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.teal.withValues(alpha: 0.12),
                        child: Icon(
                          item.analysisType == 'ai_detection'
                              ? Icons.auto_awesome
                              : item.analysisType == 'plagiarism'
                                  ? Icons.compare_arrows
                                  : Icons.fact_check,
                          color: AppTheme.teal,
                        ),
                      ),
                      title: Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${item.analysisType.toUpperCase()} • ${item.wordCount} words • ${DateFormat.yMMMd().add_Hm().format(item.createdAt.toLocal())}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (item.aiProbability != null)
                            Text(
                              'AI: ${(item.aiProbability! * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          if (item.similarityScore != null)
                            Text(
                              'Sim: ${item.similarityScore!.toStringAsFixed(0)}%',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.blueGrey.shade700,
                              ),
                            ),
                        ],
                      ),
                      onTap: () => _openReport(item.analysisId),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
