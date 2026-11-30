import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/api_constants.dart';
import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/textnexa_repository.dart';
import 'data/services/textnexa_api_service.dart';
import 'presentation/providers/analysis_provider.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/dashboard_provider.dart';
import 'presentation/providers/history_provider.dart';
import 'presentation/providers/reference_provider.dart';
import 'routing/app_router.dart';

void main() {
  final apiClient = ApiClient(baseUrl: ApiConstants.defaultBaseUrl);
  final apiService = TextNexaApiService(apiClient);
  final repository = TextNexaRepository(
    apiService: apiService,
    tokenStorage: TokenStorage(),
  );

  runApp(TextNexaApp(repository: repository));
}

class TextNexaApp extends StatelessWidget {
  final TextNexaRepository repository;

  const TextNexaApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<TextNexaRepository>.value(value: repository),
        ChangeNotifierProvider(create: (_) => AuthProvider(repository)),
        ChangeNotifierProvider(create: (_) => DashboardProvider(repository)),
        ChangeNotifierProvider(create: (_) => AnalysisProvider(repository)),
        ChangeNotifierProvider(create: (_) => HistoryProvider(repository)),
        ChangeNotifierProvider(create: (_) => ReferenceProvider(repository)),
      ],
      child: MaterialApp(
        title: 'TextNexa',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AppRouter(),
      ),
    );
  }
}
