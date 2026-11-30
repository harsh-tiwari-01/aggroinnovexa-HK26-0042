import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../data/models/analysis_model.dart';
import '../../data/models/document_model.dart';
import '../../data/repositories/textnexa_repository.dart';

/// Manages document upload, text analysis execution, active report, and export.
class AnalysisProvider extends ChangeNotifier {
  final TextNexaRepository repository;

  AnalysisProvider(this.repository);

  AnalysisResultModel? _currentResult;
  DocumentModel? _uploadedDocument;
  bool _isAnalyzing = false;
  bool _isUploading = false;
  bool _isExporting = false;
  String? _error;

  AnalysisResultModel? get currentResult => _currentResult;
  DocumentModel? get uploadedDocument => _uploadedDocument;
  bool get isAnalyzing => _isAnalyzing;
  bool get isUploading => _isUploading;
  bool get isExporting => _isExporting;
  String? get error => _error;

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void clearUploadedDocument() {
    _uploadedDocument = null;
    notifyListeners();
  }

  void setCurrentResult(AnalysisResultModel result) {
    _currentResult = result;
    notifyListeners();
  }

  Future<DocumentModel?> uploadDocument({
    required String filename,
    required Uint8List bytes,
    String? title,
  }) async {
    _isUploading = true;
    _error = null;
    notifyListeners();
    try {
      _uploadedDocument = await repository.uploadDocument(
        filename: filename,
        bytes: bytes,
        title: title,
      );
      return _uploadedDocument;
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  Future<AnalysisResultModel?> runAnalysis({
    required String mode,
    String? text,
    int? documentId,
    String? title,
    bool includeLlmFeedback = true,
    bool compareUserDocuments = false,
  }) async {
    _isAnalyzing = true;
    _error = null;
    notifyListeners();
    try {
      _currentResult = await repository.runAnalysis(
        mode: mode,
        text: text,
        documentId: documentId,
        title: title,
        includeLlmFeedback: includeLlmFeedback,
        compareUserDocuments: compareUserDocuments,
      );
      return _currentResult;
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  Future<AnalysisResultModel?> fetchAnalysis(int analysisId) async {
    _isAnalyzing = true;
    _error = null;
    notifyListeners();
    try {
      _currentResult = await repository.getAnalysis(analysisId);
      return _currentResult;
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  Future<Uint8List?> exportReport(int analysisId, {String format = 'pdf'}) async {
    _isExporting = true;
    _error = null;
    notifyListeners();
    try {
      return await repository.exportReport(analysisId, format: format);
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }
}
