import 'package:flutter/foundation.dart';

import '../../data/models/analysis_model.dart';
import '../../data/repositories/textnexa_repository.dart';

/// Manages analysis history search, filtering, and deletion.
class HistoryProvider extends ChangeNotifier {
  final TextNexaRepository repository;

  HistoryProvider(this.repository);

  List<AnalysisHistoryItemModel> _items = [];
  bool _isLoading = false;
  String? _error;
  String _selectedType = 'all';
  String _searchQuery = '';

  List<AnalysisHistoryItemModel> get items => _items;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get selectedType => _selectedType;
  String get searchQuery => _searchQuery;

  Future<void> loadHistory({String? analysisType, String? search}) async {
    if (analysisType != null) _selectedType = analysisType;
    if (search != null) _searchQuery = search;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await repository.getHistory(
        analysisType: _selectedType,
        search: _searchQuery,
      );
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteReport(int analysisId) async {
    _error = null;
    try {
      await repository.deleteAnalysis(analysisId);
      _items.removeWhere((item) => item.analysisId == analysisId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
