/// API endpoint constants and runtime base URL defaults.
class ApiConstants {
  static const String defaultBaseUrl = String.fromEnvironment(
    'TEXTNEXA_API_URL',
    defaultValue: 'http://localhost:8000',
  );

  static const String health = '/health';

  // Authentication
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String me = '/auth/me';
  static const String changePassword = '/auth/change-password';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String logout = '/auth/logout';

  // Analysis
  static const String aiDetection = '/analysis/ai-detection';
  static const String plagiarism = '/analysis/plagiarism';
  static const String fullAnalysis = '/analysis/full-analysis';
  static const String history = '/analysis/history';
  static const String stats = '/analysis/stats';
  static String analysisDetail(int id) => '/analysis/$id';

  // Documents & References
  static const String uploadDocument = '/documents/upload';
  static const String documents = '/documents';
  static String documentDetail(int id) => '/documents/$id';

  static const String uploadReference = '/references/upload';
  static const String references = '/references';
  static String referenceDetail(int id) => '/references/$id';

  // Reports
  static String report(int id) => '/reports/$id';
  static String exportReport(int id) => '/reports/$id/export';
}
