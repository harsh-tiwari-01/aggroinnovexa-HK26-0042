import 'dart:typed_data';

import '../../core/constants/api_constants.dart';
import '../../core/network/token_storage.dart';
import '../models/analysis_model.dart';
import '../models/document_model.dart';
import '../models/user_model.dart';
import '../services/textnexa_api_service.dart';

/// Clean Architecture repository coordinating API calls and token persistence.
class TextNexaRepository {
  final TextNexaApiService apiService;
  final TokenStorage tokenStorage;

  TextNexaRepository({
    required this.apiService,
    required this.tokenStorage,
  }) {
    apiService.client.onRefreshToken = tryRefreshSession;
  }

  Future<void> initBaseUrl() async {
    final saved = await tokenStorage.readBaseUrl();
    if (saved != null && saved.isNotEmpty) {
      apiService.client.baseUrl = saved;
    }
  }

  Future<void> setBaseUrl(String baseUrl) async {
    apiService.client.baseUrl = baseUrl.trim();
    await tokenStorage.saveBaseUrl(apiService.client.baseUrl);
  }

  String get currentBaseUrl => apiService.client.baseUrl;

  Future<Map<String, dynamic>> checkHealth() => apiService.checkHealth();

  Future<UserModel?> restoreSession() async {
    await initBaseUrl();
    final (access, refresh) = await tokenStorage.readTokens();
    if (access == null || access.isEmpty) {
      return null;
    }
    apiService.client.setTokens(accessToken: access, refreshToken: refresh);
    try {
      return await apiService.getMe();
    } catch (_) {
      if (refresh != null && await tryRefreshSession()) {
        return await apiService.getMe();
      }
      await tokenStorage.clearTokens();
      apiService.client.setTokens(accessToken: null, refreshToken: null);
      return null;
    }
  }

  Future<bool> tryRefreshSession() async {
    final refresh = apiService.client.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final session = await apiService.refresh(refresh);
      apiService.client.setTokens(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      await tokenStorage.saveTokens(session.accessToken, session.refreshToken);
      return true;
    } catch (_) {
      await tokenStorage.clearTokens();
      apiService.client.setTokens(accessToken: null, refreshToken: null);
      return false;
    }
  }

  Future<UserModel> login(String email, String password) async {
    final session = await apiService.login(email: email, password: password);
    apiService.client.setTokens(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
    );
    await tokenStorage.saveTokens(session.accessToken, session.refreshToken);
    return session.user;
  }

  Future<UserModel> register(
      String email, String fullName, String password) async {
    final session = await apiService.register(
      email: email,
      fullName: fullName,
      password: password,
    );
    apiService.client.setTokens(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
    );
    await tokenStorage.saveTokens(session.accessToken, session.refreshToken);
    return session.user;
  }

  Future<void> logout() async {
    await apiService.logout();
    await tokenStorage.clearTokens();
    apiService.client.setTokens(accessToken: null, refreshToken: null);
  }

  Future<UserModel> updateProfile(String fullName) =>
      apiService.updateProfile(fullName);

  Future<void> changePassword(String currentPassword, String newPassword) =>
      apiService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

  Future<Map<String, dynamic>> forgotPassword(String email) =>
      apiService.forgotPassword(email);

  Future<void> resetPassword(
          String email, String resetToken, String newPassword) =>
      apiService.resetPassword(
        email: email,
        resetToken: resetToken,
        newPassword: newPassword,
      );

  Future<DocumentModel> uploadDocument({
    required String filename,
    required Uint8List bytes,
    String? title,
  }) =>
      apiService.uploadDocument(filename: filename, bytes: bytes, title: title);

  Future<AnalysisResultModel> runAnalysis({
    required String mode, // full | ai_detection | plagiarism
    String? text,
    int? documentId,
    String? title,
    bool includeLlmFeedback = true,
    bool compareUserDocuments = false,
  }) {
    final endpoint = switch (mode) {
      'ai_detection' => ApiConstants.aiDetection,
      'plagiarism' => ApiConstants.plagiarism,
      _ => ApiConstants.fullAnalysis,
    };
    return apiService.analyzeText(
      endpoint: endpoint,
      text: text,
      documentId: documentId,
      title: title,
      includeLlmFeedback: includeLlmFeedback,
      compareUserDocuments: compareUserDocuments,
    );
  }

  Future<DashboardStatsModel> getDashboardStats() =>
      apiService.getDashboardStats();

  Future<List<AnalysisHistoryItemModel>> getHistory({
    String? analysisType,
    String? search,
  }) =>
      apiService.getHistory(analysisType: analysisType, search: search);

  Future<AnalysisResultModel> getAnalysis(int analysisId) =>
      apiService.getAnalysis(analysisId);

  Future<void> deleteAnalysis(int analysisId) =>
      apiService.deleteAnalysis(analysisId);

  Future<Uint8List> exportReport(int analysisId, {String format = 'pdf'}) =>
      apiService.exportReport(analysisId, format: format);

  Future<List<ReferenceDocumentModel>> getReferences() =>
      apiService.getReferences();

  Future<ReferenceDocumentModel> uploadReferenceFile({
    required String title,
    String? sourceName,
    required String filename,
    required Uint8List bytes,
  }) =>
      apiService.uploadReferenceFile(
        title: title,
        sourceName: sourceName,
        filename: filename,
        bytes: bytes,
      );

  Future<ReferenceDocumentModel> uploadReferenceText({
    required String title,
    String? sourceName,
    required String text,
  }) =>
      apiService.uploadReferenceText(
        title: title,
        sourceName: sourceName,
        text: text,
      );

  Future<void> deleteReference(int referenceId) =>
      apiService.deleteReference(referenceId);
}
