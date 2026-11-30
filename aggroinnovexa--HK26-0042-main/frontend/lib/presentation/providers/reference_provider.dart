import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../data/models/document_model.dart';
import '../../data/repositories/textnexa_repository.dart';

/// Manages indexed reference corpus documents for internal similarity checking.
class ReferenceProvider extends ChangeNotifier {
  final TextNexaRepository repository;

  ReferenceProvider(this.repository);

  List<ReferenceDocumentModel> _references = [];
  bool _isLoading = false;
  String? _error;

  List<ReferenceDocumentModel> get references => _references;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadReferences() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _references = await repository.getReferences();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> uploadReferenceText({
    required String title,
    String? sourceName,
    required String text,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final created = await repository.uploadReferenceText(
        title: title,
        sourceName: sourceName,
        text: text,
      );
      _references.insert(0, created);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> uploadReferenceFile({
    required String title,
    String? sourceName,
    required String filename,
    required Uint8List bytes,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final created = await repository.uploadReferenceFile(
        title: title,
        sourceName: sourceName,
        filename: filename,
        bytes: bytes,
      );
      _references.insert(0, created);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteReference(int id) async {
    _error = null;
    try {
      await repository.deleteReference(id);
      _references.removeWhere((r) => r.id == id);
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
