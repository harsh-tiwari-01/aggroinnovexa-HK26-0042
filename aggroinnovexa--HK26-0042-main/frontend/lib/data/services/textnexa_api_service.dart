import 'dart:typed_data';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_client.dart';
import '../models/analysis_model.dart';
import '../models/document_model.dart';
import '../models/user_model.dart';

/// Low-level service mapping TextNexa FastAPI endpoints to strongly typed models.
class TextNexaApiService {
  final ApiClient client;

  TextNexaApiService(this.client);

  Future<Map<String, dynamic>> checkHealth() async {
    final res = await client.get(ApiConstants.health, retryOn401: false);
    return Map<String, dynamic>.from(res as Map);
  }

  Future<AuthSessionModel> register({
    required String email,
    required String fullName,
    required String password,
  }) async {
    final res = await client.post(
      ApiConstants.register,
      body: {'email': email, 'full_name': fullName, 'password': password},
      retryOn401: false,
    );
    return AuthSessionModel.fromJson(res as Map<String, dynamic>);
  }

  Future<AuthSessionModel> login({
    required String email,
    required String password,
  }) async {
    final res = await client.post(
      ApiConstants.login,
      body: {'email': email, 'password': password},
      retryOn401: false,
    );
    return AuthSessionModel.fromJson(res as Map<String, dynamic>);
  }

  Future<AuthSessionModel> refresh(String refreshToken) async {
    final res = await client.post(
      ApiConstants.refresh,
      body: {'refresh_token': refreshToken},
      retryOn401: false,
    );
    return AuthSessionModel.fromJson(res as Map<String, dynamic>);
  }

  Future<UserModel> getMe() async {
    final res = await client.get(ApiConstants.me);
    return UserModel.fromJson(res as Map<String, dynamic>);
  }

  Future<UserModel> updateProfile(String fullName) async {
    final res = await client.put(
      ApiConstants.me,
      body: {'full_name': fullName},
    );
    return UserModel.fromJson(res as Map<String, dynamic>);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await client.post(
      ApiConstants.changePassword,
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final res = await client.post(
      ApiConstants.forgotPassword,
      body: {'email': email},
      retryOn401: false,
    );
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String newPassword,
  }) async {
    await client.post(
      ApiConstants.resetPassword,
      body: {
        'email': email,
        'reset_token': resetToken,
        'new_password': newPassword,
      },
      retryOn401: false,
    );
  }

  Future<void> logout() async {
    try {
      await client.post(ApiConstants.logout, retryOn401: false);
    } catch (_) {}
  }

  Future<DocumentModel> uploadDocument({
    required String filename,
    required Uint8List bytes,
    String? title,
  }) async {
    final res = await client.uploadFile(
      ApiConstants.uploadDocument,
      filename: filename,
      bytes: bytes,
      fields: title != null ? {'title': title} : null,
    );
    return DocumentModel.fromJson(res as Map<String, dynamic>);
  }

  Future<AnalysisResultModel> analyzeText({
    required String endpoint,
    String? text,
    int? documentId,
    String? title,
    bool includeLlmFeedback = true,
    bool compareUserDocuments = false,
  }) async {
    final res = await client.post(
      endpoint,
      body: {
        if (text != null) 'text': text,
        if (documentId != null) 'document_id': documentId,
        if (title != null && title.isNotEmpty) 'title': title,
        'include_llm_feedback': includeLlmFeedback,
        'compare_user_documents': compareUserDocuments,
      },
    );
    return AnalysisResultModel.fromJson(res as Map<String, dynamic>);
  }

  Future<DashboardStatsModel> getDashboardStats() async {
    final res = await client.get(ApiConstants.stats);
    return DashboardStatsModel.fromJson(res as Map<String, dynamic>);
  }

  Future<List<AnalysisHistoryItemModel>> getHistory({
    String? analysisType,
    String? search,
  }) async {
    final params = <String, String>{};
    if (analysisType != null && analysisType != 'all') {
      params['analysis_type'] = analysisType;
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    final res = await client.get(ApiConstants.history, queryParams: params);
    return (res as List<dynamic>)
        .map((e) => AnalysisHistoryItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AnalysisResultModel> getAnalysis(int analysisId) async {
    final res = await client.get(ApiConstants.analysisDetail(analysisId));
    return AnalysisResultModel.fromJson(res as Map<String, dynamic>);
  }

  Future<void> deleteAnalysis(int analysisId) async {
    await client.delete(ApiConstants.analysisDetail(analysisId));
  }

  Future<Uint8List> exportReport(int analysisId, {String format = 'pdf'}) async {
    return client.postBytes(
      ApiConstants.exportReport(analysisId),
      body: {'format': format},
    );
  }

  Future<List<ReferenceDocumentModel>> getReferences() async {
    final res = await client.get(ApiConstants.references);
    return (res as List<dynamic>)
        .map((e) => ReferenceDocumentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ReferenceDocumentModel> uploadReferenceFile({
    required String title,
    String? sourceName,
    required String filename,
    required Uint8List bytes,
  }) async {
    final res = await client.uploadFile(
      ApiConstants.uploadReference,
      filename: filename,
      bytes: bytes,
      fields: {
        'title': title,
        if (sourceName != null && sourceName.isNotEmpty)
          'source_name': sourceName,
      },
    );
    return ReferenceDocumentModel.fromJson(res as Map<String, dynamic>);
  }

  Future<ReferenceDocumentModel> uploadReferenceText({
    required String title,
    String? sourceName,
    required String text,
  }) async {
    final res = await client.post(
      ApiConstants.uploadReference,
      body: {
        'title': title,
        if (sourceName != null && sourceName.isNotEmpty)
          'source_name': sourceName,
        'text': text,
      },
    );
    return ReferenceDocumentModel.fromJson(res as Map<String, dynamic>);
  }

  Future<void> deleteReference(int referenceId) async {
    await client.delete(ApiConstants.referenceDetail(referenceId));
  }
}
