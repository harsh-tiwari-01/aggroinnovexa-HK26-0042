import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:textnexa/core/network/api_client.dart';
import 'package:textnexa/core/network/token_storage.dart';
import 'package:textnexa/data/models/analysis_model.dart';
import 'package:textnexa/data/repositories/textnexa_repository.dart';
import 'package:textnexa/data/services/textnexa_api_service.dart';
import 'package:textnexa/main.dart';
import 'package:provider/provider.dart';
import 'package:textnexa/presentation/providers/analysis_provider.dart';
import 'package:textnexa/presentation/screens/results_screen.dart';
import 'package:textnexa/presentation/screens/sentence_analysis_screen.dart';

TextNexaRepository _buildMockRepository({
  bool failLogin = false,
  Duration analysisDelay = Duration.zero,
}) {
  SharedPreferences.setMockInitialValues({});
  final mockHttp = MockClient((request) async {
    if (request.url.path == '/auth/login') {
      if (failLogin) {
        return http.Response(
          jsonEncode({'detail': 'Invalid email or password.'}),
          401,
        );
      }
      return http.Response(
        jsonEncode({
          'access_token': 'mock-access',
          'refresh_token': 'mock-refresh',
          'token_type': 'bearer',
          'expires_in': 1800,
          'user': {
            'id': 1,
            'email': 'tester@textnexa.dev',
            'full_name': 'Tester Account',
            'role': 'user',
            'is_active': true,
            'created_at': '2026-11-30T10:00:00Z',
          },
        }),
        200,
      );
    }

    if (request.url.path == '/analysis/stats') {
      return http.Response(
        jsonEncode({
          'total_documents': 2,
          'total_analyses': 1,
          'ai_detection_count': 0,
          'plagiarism_count': 0,
          'full_analysis_count': 1,
          'total_reference_documents': 1,
          'avg_ai_probability': 0.32,
          'avg_similarity_score': 12.0,
          'avg_originality_score': 88.0,
          'recent_analyses': [],
        }),
        200,
      );
    }

    if (request.url.path == '/analysis/history') {
      return http.Response(jsonEncode([]), 200);
    }

    if (request.url.path == '/references') {
      return http.Response(jsonEncode([]), 200);
    }

    if (request.url.path == '/analysis/full-analysis') {
      if (analysisDelay > Duration.zero) {
        await Future<void>.delayed(analysisDelay);
      }
      return http.Response(
        jsonEncode({
          'id': 42,
          'user_id': 1,
          'document_id': null,
          'title': 'Test Essay',
          'analysis_type': 'full',
          'word_count': 18,
          'char_count': 120,
          'sentence_count': 2,
          'ai_probability': 0.25,
          'human_probability': 0.75,
          'ai_confidence': 'medium',
          'similarity_score': 10.0,
          'originality_score': 90.0,
          'readability_score': 64.5,
          'ai_signals': {
            'avg_sentence_length': 9.0,
            'sentence_length_std': 1.0,
            'vocabulary_diversity': 0.85,
            'repeated_phrase_ratio': 0.0,
            'word_frequency_entropy': 3.5,
            'sentence_complexity': 5.1,
            'burstiness': 0.11,
            'perplexity': 42.1,
            'model_available': true,
            'model_status': 'Loaded and active',
          },
          'sentences': [
            {
              'index': 0,
              'text': 'Human authors vary phrasing naturally.',
              'indicator': 'human_like',
              'ai_score': 0.20,
              'similarity_score': 0.0,
              'explanation': 'Low AI predictability.',
            },
            {
              'index': 1,
              'text': 'Uniform transitions can appear mechanical.',
              'indicator': 'needs_manual_review',
              'ai_score': 0.48,
              'similarity_score': 0.0,
              'explanation': 'Borderline score.',
            },
          ],
          'plagiarism_matches': [],
          'writing_metrics': {
            'flesch_reading_ease': 64.5,
            'flesch_kincaid_grade': 8.2,
            'readability_label': 'Standard / Clear',
            'vocabulary_diversity': 0.85,
            'avg_sentence_length': 9.0,
            'sentence_structure_summary': {},
            'repeated_words': [],
            'grammar_suggestions': ['No major issues detected.'],
            'recommendations': ['Balanced sentence variety.'],
            'llm_available': false,
            'llm_suggestions': [],
          },
          'comparison_scope_details': {},
          'summary': 'Estimated AI indicator: 25.0%.',
          'limitations': ['Internal corpus only.'],
          'disclaimer':
              'AI detection results are probabilistic estimates, not proof.',
          'created_at': '2026-11-30T10:05:00Z',
        }),
        200,
      );
    }

    return http.Response(Uint8List(0), 404);
  });

  final client = ApiClient(
    baseUrl: 'http://localhost:8000',
    httpClient: mockHttp,
  );
  return TextNexaRepository(
    apiService: TextNexaApiService(client),
    tokenStorage: TokenStorage(),
  );
}

void main() {
  testWidgets('Login validation, error display, and authenticated navigation',
      (tester) async {
    final repo = _buildMockRepository(failLogin: true);
    await tester.pumpWidget(TextNexaApp(repository: repo));
    await tester.pumpAndSettle();

    expect(find.text('TextNexa'), findsOneWidget);

    // Empty submit triggers validators
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Email address is required.'), findsOneWidget);

    // Invalid credentials show backend error
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'), 'bad@example.com');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'), 'wrongpass1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid email or password.'), findsOneWidget);
  });

  testWidgets('Successful login -> Dashboard -> Text Analysis -> Loading -> Results',
      (tester) async {
    final repo = _buildMockRepository(
      analysisDelay: const Duration(milliseconds: 50),
    );
    await tester.pumpWidget(TextNexaApp(repository: repo));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'), 'tester@textnexa.dev');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'), 'StrongPassword123!');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsWidgets);

    // Navigate to Analyze tab
    await tester.tap(find.text('Quick Analysis'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Submission Text'),
      'This is a sufficiently long test essay with enough characters for full analysis validation.',
    );
    await tester.pump();
    expect(find.textContaining('words'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'Analyze Content'));
    await tester.pump();
    expect(find.text('Running NLP Pipeline...'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('AI Content Indicator'), findsOneWidget);
    expect(find.textContaining('probabilistic estimates'), findsOneWidget);

    // Open sentence-level analysis screen
    await tester.tap(find.widgetWithText(FilledButton, 'Inspect Sentences'));
    await tester.pumpAndSettle();
    expect(find.byType(SentenceAnalysisScreen), findsOneWidget);
    expect(find.text('Human authors vary phrasing naturally.'), findsWidgets);
  });

  testWidgets('Results screen shows honest notice when AI classifier is unavailable',
      (tester) async {
    final repo = _buildMockRepository();
    final result = AnalysisResultModel(
      id: 7,
      userId: 1,
      title: 'Offline Fallback',
      analysisType: 'ai_detection',
      wordCount: 30,
      charCount: 180,
      sentenceCount: 2,
      aiProbability: null,
      humanProbability: null,
      aiConfidence: 'unavailable',
      sentences: const [],
      plagiarismMatches: const [],
      comparisonScopeDetails: const {},
      limitations: const ['Pretrained AI classifier weights unavailable.'],
      disclaimer: 'AI detection results are probabilistic estimates.',
      createdAt: DateTime.now(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AnalysisProvider>(
        create: (_) => AnalysisProvider(repo),
        child: MaterialApp(
          home: ResultsScreen(result: result),
        ),
      ),
    );
    expect(find.text('AI Classifier Unavailable'), findsOneWidget);
  });
}
