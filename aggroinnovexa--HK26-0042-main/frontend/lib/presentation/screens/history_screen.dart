import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/analysis_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/history_provider.dart';
import 'results_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HistoryProvider>().loadHistory();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  Future<void> _deleteReport(int analysisId) async {
    final ok = await context.read<HistoryProvider>().deleteReport(analysisId);
    if (ok && mounted) {
      context.read<DashboardProvider>().loadStats();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Analysis report deleted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Analysis History',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: () => history.loadHistory(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search reports by title...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              history.loadHistory(search: '');
                            },
                            icon: const Icon(Icons.clear),
                          )
                        : null,
                  ),
                  onSubmitted: (v) => history.loadHistory(search: v),
                  onChanged: (v) => history.loadHistory(search: v),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in const {
                        'all': 'All Types',
                        'full': 'Full Analysis',
                        'ai_detection': 'AI Detection',
                        'plagiarism': 'Similarity / Plagiarism',
                      }.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(entry.value),
                            selected: history.selectedType == entry.key,
                            onSelected: (_) =>
                                history.loadHistory(analysisType: entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: history.isLoading
                ? const Center(child: CircularProgressIndicator())
                : history.items.isEmpty
                    ? const Center(
                        child: Text('No matching analysis reports found.'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: history.items.length,
                        itemBuilder: (context, index) {
                          final item = history.items[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              title: Text(
                                item.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                '${item.analysisType} • ${item.wordCount} words • ${DateFormat.yMMMd().add_Hm().format(item.createdAt.toLocal())}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (item.aiProbability != null)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: Chip(
                                        label: Text(
                                          'AI ${(item.aiProbability! * 100).toStringAsFixed(0)}%',
                                        ),
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: 'Delete report',
                                    onPressed: () =>
                                        _deleteReport(item.analysisId),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () => _openReport(item.analysisId),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
