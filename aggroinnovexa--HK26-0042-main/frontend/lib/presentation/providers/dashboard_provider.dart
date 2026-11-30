import 'package:flutter/foundation.dart';

import '../../data/models/analysis_model.dart';
import '../../data/repositories/textnexa_repository.dart';

/// Loads dashboard user statistics and recent analysis summaries.
class DashboardProvider extends ChangeNotifier {
  final TextNexaRepository repository;

  DashboardProvider(this.repository);

  DashboardStatsModel? _stats;
  bool _isLoading = false;
  String? _error;

  DashboardStatsModel? get stats => _stats;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadStats() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _stats = await repository.getDashboardStats();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
