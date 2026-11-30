import 'package:flutter/foundation.dart';

import '../../data/models/user_model.dart';
import '../../data/repositories/textnexa_repository.dart';

/// Manages user authentication state, session restoration, and profile updates.
class AuthProvider extends ChangeNotifier {
  final TextNexaRepository repository;

  AuthProvider(this.repository);

  UserModel? _user;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _error;

  UserModel? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get error => _error;
  String get baseUrl => repository.currentBaseUrl;

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      _user = await repository.restoreSession();
    } catch (_) {
      _user = null;
    } finally {
      _isLoading = false;
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _user = await repository.login(email, password);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register(String email, String fullName, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _user = await repository.register(email, fullName, password);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile(String fullName) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _user = await repository.updateProfile(fullName);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword(String currentPassword, String newPassword) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await repository.changePassword(currentPassword, newPassword);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> forgotPassword(String email) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      return await repository.forgotPassword(email);
    } catch (e) {
      _error = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resetPassword(
      String email, String resetToken, String newPassword) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await repository.resetPassword(email, resetToken, newPassword);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setBaseUrl(String newBaseUrl) async {
    await repository.setBaseUrl(newBaseUrl);
    notifyListeners();
  }

  Future<Map<String, dynamic>?> checkHealth() async {
    try {
      return await repository.checkHealth();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> logout() async {
    await repository.logout();
    _user = null;
    _error = null;
    notifyListeners();
  }
}
