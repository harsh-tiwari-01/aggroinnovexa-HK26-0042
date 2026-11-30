class SentenceAnalysisModel {
  final int index;
  final String text;
  final String indicator; // ai_like, human_like, high_similarity, needs_manual_review
  final double? aiScore;
  final double similarityScore;
  final String? matchedSource;
  final String? matchedText;
  final String explanation;

  const SentenceAnalysisModel({
    required this.index,
    required this.text,
    required this.indicator,
    this.aiScore,
    required this.similarityScore,
    this.matchedSource,
    this.matchedText,
    required this.explanation,
  });

  factory SentenceAnalysisModel.fromJson(Map<String, dynamic> json) {
    return SentenceAnalysisModel(
      index: (json['index'] as num).toInt(),
      text: json['text'] as String,
      indicator: (json['indicator'] as String?) ?? 'needs_manual_review',
      aiScore: (json['ai_score'] as num?)?.toDouble(),
      similarityScore: (json['similarity_score'] as num?)?.toDouble() ?? 0.0,
      matchedSource: json['matched_source'] as String?,
      matchedText: json['matched_text'] as String?,
      explanation: (json['explanation'] as String?) ?? '',
    );
  }
}

class PlagiarismMatchModel {
  final int? id;
  final int? referenceDocumentId;
  final String sourceTitle;
  final String matchType;
  final String comparisonScope;
  final String submittedSentence;
  final String matchedSentence;
  final int sentenceIndex;
  final double tfidfSimilarity;
  final double semanticSimilarity;
  final double combinedSimilarity;
  final String explanation;

  const PlagiarismMatchModel({
    this.id,
    this.referenceDocumentId,
    required this.sourceTitle,
    required this.matchType,
    required this.comparisonScope,
    required this.submittedSentence,
    required this.matchedSentence,
    required this.sentenceIndex,
    required this.tfidfSimilarity,
    required this.semanticSimilarity,
    required this.combinedSimilarity,
    required this.explanation,
  });

  factory PlagiarismMatchModel.fromJson(Map<String, dynamic> json) {
    return PlagiarismMatchModel(
      id: (json['id'] as num?)?.toInt(),
      referenceDocumentId: (json['reference_document_id'] as num?)?.toInt(),
      sourceTitle: (json['source_title'] as String?) ?? 'Reference',
      matchType: (json['match_type'] as String?) ?? 'semantic_paraphrase',
      comparisonScope:
          (json['comparison_scope'] as String?) ?? 'internal_database_similarity',
      submittedSentence: (json['submitted_sentence'] as String?) ?? '',
      matchedSentence: (json['matched_sentence'] as String?) ?? '',
      sentenceIndex: (json['sentence_index'] as num?)?.toInt() ?? 0,
      tfidfSimilarity: (json['tfidf_similarity'] as num?)?.toDouble() ?? 0.0,
      semanticSimilarity:
          (json['semantic_similarity'] as num?)?.toDouble() ?? 0.0,
      combinedSimilarity:
          (json['combined_similarity'] as num?)?.toDouble() ?? 0.0,
      explanation: (json['explanation'] as String?) ?? '',
    );
  }
}

class AISignalsModel {
  final double avgSentenceLength;
  final double sentenceLengthStd;
  final double vocabularyDiversity;
  final double repeatedPhraseRatio;
  final double wordFrequencyEntropy;
  final double sentenceComplexity;
  final double burstiness;
  final double? perplexity;
  final String? perplexityModel;
  final String? classifierModel;
  final double? classifierAiScore;
  final bool modelAvailable;
  final String modelStatus;

  const AISignalsModel({
    required this.avgSentenceLength,
    required this.sentenceLengthStd,
    required this.vocabularyDiversity,
    required this.repeatedPhraseRatio,
    required this.wordFrequencyEntropy,
    required this.sentenceComplexity,
    required this.burstiness,
    this.perplexity,
    this.perplexityModel,
    this.classifierModel,
    this.classifierAiScore,
    required this.modelAvailable,
    required this.modelStatus,
  });

  factory AISignalsModel.fromJson(Map<String, dynamic> json) {
    return AISignalsModel(
      avgSentenceLength:
          (json['avg_sentence_length'] as num?)?.toDouble() ?? 0.0,
      sentenceLengthStd:
          (json['sentence_length_std'] as num?)?.toDouble() ?? 0.0,
      vocabularyDiversity:
          (json['vocabulary_diversity'] as num?)?.toDouble() ?? 0.0,
      repeatedPhraseRatio:
          (json['repeated_phrase_ratio'] as num?)?.toDouble() ?? 0.0,
      wordFrequencyEntropy:
          (json['word_frequency_entropy'] as num?)?.toDouble() ?? 0.0,
      sentenceComplexity:
          (json['sentence_complexity'] as num?)?.toDouble() ?? 0.0,
      burstiness: (json['burstiness'] as num?)?.toDouble() ?? 0.0,
      perplexity: (json['perplexity'] as num?)?.toDouble(),
      perplexityModel: json['perplexity_model'] as String?,
      classifierModel: json['classifier_model'] as String?,
      classifierAiScore: (json['classifier_ai_score'] as num?)?.toDouble(),
      modelAvailable: (json['model_available'] as bool?) ?? false,
      modelStatus: (json['model_status'] as String?) ?? '',
    );
  }
}

class WritingMetricsModel {
  final double fleschReadingEase;
  final double fleschKincaidGrade;
  final String readabilityLabel;
  final double vocabularyDiversity;
  final double avgSentenceLength;
  final Map<String, dynamic> sentenceStructureSummary;
  final List<Map<String, dynamic>> repeatedWords;
  final List<String> grammarSuggestions;
  final List<String> recommendations;
  final bool llmAvailable;
  final String? llmSummary;
  final String? llmFeedback;
  final List<String> llmSuggestions;

  const WritingMetricsModel({
    required this.fleschReadingEase,
    required this.fleschKincaidGrade,
    required this.readabilityLabel,
    required this.vocabularyDiversity,
    required this.avgSentenceLength,
    required this.sentenceStructureSummary,
    required this.repeatedWords,
    required this.grammarSuggestions,
    required this.recommendations,
    required this.llmAvailable,
    this.llmSummary,
    this.llmFeedback,
    required this.llmSuggestions,
  });

  factory WritingMetricsModel.fromJson(Map<String, dynamic> json) {
    return WritingMetricsModel(
      fleschReadingEase:
          (json['flesch_reading_ease'] as num?)?.toDouble() ?? 0.0,
      fleschKincaidGrade:
          (json['flesch_kincaid_grade'] as num?)?.toDouble() ?? 0.0,
      readabilityLabel: (json['readability_label'] as String?) ?? 'Standard',
      vocabularyDiversity:
          (json['vocabulary_diversity'] as num?)?.toDouble() ?? 0.0,
      avgSentenceLength:
          (json['avg_sentence_length'] as num?)?.toDouble() ?? 0.0,
      sentenceStructureSummary:
          (json['sentence_structure_summary'] as Map<String, dynamic>?) ?? {},
      repeatedWords: (json['repeated_words'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      grammarSuggestions: (json['grammar_suggestions'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      recommendations: (json['recommendations'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      llmAvailable: (json['llm_available'] as bool?) ?? false,
      llmSummary: json['llm_summary'] as String?,
      llmFeedback: json['llm_feedback'] as String?,
      llmSuggestions: (json['llm_suggestions'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class AnalysisResultModel {
  final int id;
  final int userId;
  final int? documentId;
  final String title;
  final String analysisType;
  final int wordCount;
  final int charCount;
  final int sentenceCount;
  final double? aiProbability;
  final double? humanProbability;
  final String? aiConfidence;
  final double? similarityScore;
  final double? originalityScore;
  final double? readabilityScore;
  final AISignalsModel? aiSignals;
  final List<SentenceAnalysisModel> sentences;
  final List<PlagiarismMatchModel> plagiarismMatches;
  final WritingMetricsModel? writingMetrics;
  final Map<String, dynamic> comparisonScopeDetails;
  final String? summary;
  final List<String> limitations;
  final String disclaimer;
  final DateTime createdAt;

  const AnalysisResultModel({
    required this.id,
    required this.userId,
    this.documentId,
    required this.title,
    required this.analysisType,
    required this.wordCount,
    required this.charCount,
    required this.sentenceCount,
    this.aiProbability,
    this.humanProbability,
    this.aiConfidence,
    this.similarityScore,
    this.originalityScore,
    this.readabilityScore,
    this.aiSignals,
    required this.sentences,
    required this.plagiarismMatches,
    this.writingMetrics,
    required this.comparisonScopeDetails,
    this.summary,
    required this.limitations,
    required this.disclaimer,
    required this.createdAt,
  });

  factory AnalysisResultModel.fromJson(Map<String, dynamic> json) {
    return AnalysisResultModel(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      documentId: (json['document_id'] as num?)?.toInt(),
      title: (json['title'] as String?) ?? 'Untitled Analysis',
      analysisType: (json['analysis_type'] as String?) ?? 'full',
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      charCount: (json['char_count'] as num?)?.toInt() ?? 0,
      sentenceCount: (json['sentence_count'] as num?)?.toInt() ?? 0,
      aiProbability: (json['ai_probability'] as num?)?.toDouble(),
      humanProbability: (json['human_probability'] as num?)?.toDouble(),
      aiConfidence: json['ai_confidence'] as String?,
      similarityScore: (json['similarity_score'] as num?)?.toDouble(),
      originalityScore: (json['originality_score'] as num?)?.toDouble(),
      readabilityScore: (json['readability_score'] as num?)?.toDouble(),
      aiSignals: json['ai_signals'] is Map<String, dynamic>
          ? AISignalsModel.fromJson(json['ai_signals'] as Map<String, dynamic>)
          : null,
      sentences: (json['sentences'] as List<dynamic>? ?? [])
          .map((e) => SentenceAnalysisModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      plagiarismMatches: (json['plagiarism_matches'] as List<dynamic>? ?? [])
          .map((e) => PlagiarismMatchModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      writingMetrics: json['writing_metrics'] is Map<String, dynamic>
          ? WritingMetricsModel.fromJson(
              json['writing_metrics'] as Map<String, dynamic>,
            )
          : null,
      comparisonScopeDetails:
          (json['comparison_scope_details'] as Map<String, dynamic>?) ?? {},
      summary: json['summary'] as String?,
      limitations: (json['limitations'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      disclaimer: (json['disclaimer'] as String?) ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class AnalysisHistoryItemModel {
  final int id;
  final int analysisId;
  final int? documentId;
  final String title;
  final String analysisType;
  final double? aiProbability;
  final double? similarityScore;
  final double? originalityScore;
  final int wordCount;
  final String status;
  final DateTime createdAt;

  const AnalysisHistoryItemModel({
    required this.id,
    required this.analysisId,
    this.documentId,
    required this.title,
    required this.analysisType,
    this.aiProbability,
    this.similarityScore,
    this.originalityScore,
    required this.wordCount,
    required this.status,
    required this.createdAt,
  });

  factory AnalysisHistoryItemModel.fromJson(Map<String, dynamic> json) {
    return AnalysisHistoryItemModel(
      id: (json['id'] as num).toInt(),
      analysisId: (json['analysis_id'] as num).toInt(),
      documentId: (json['document_id'] as num?)?.toInt(),
      title: (json['title'] as String?) ?? 'Untitled',
      analysisType: (json['analysis_type'] as String?) ?? 'full',
      aiProbability: (json['ai_probability'] as num?)?.toDouble(),
      similarityScore: (json['similarity_score'] as num?)?.toDouble(),
      originalityScore: (json['originality_score'] as num?)?.toDouble(),
      wordCount: (json['word_count'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? 'completed',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class DashboardStatsModel {
  final int totalDocuments;
  final int totalAnalyses;
  final int aiDetectionCount;
  final int plagiarismCount;
  final int fullAnalysisCount;
  final int totalReferenceDocuments;
  final double? avgAiProbability;
  final double? avgSimilarityScore;
  final double? avgOriginalityScore;
  final List<AnalysisHistoryItemModel> recentAnalyses;

  const DashboardStatsModel({
    required this.totalDocuments,
    required this.totalAnalyses,
    required this.aiDetectionCount,
    required this.plagiarismCount,
    required this.fullAnalysisCount,
    required this.totalReferenceDocuments,
    this.avgAiProbability,
    this.avgSimilarityScore,
    this.avgOriginalityScore,
    required this.recentAnalyses,
  });

  factory DashboardStatsModel.fromJson(Map<String, dynamic> json) {
    return DashboardStatsModel(
      totalDocuments: (json['total_documents'] as num?)?.toInt() ?? 0,
      totalAnalyses: (json['total_analyses'] as num?)?.toInt() ?? 0,
      aiDetectionCount: (json['ai_detection_count'] as num?)?.toInt() ?? 0,
      plagiarismCount: (json['plagiarism_count'] as num?)?.toInt() ?? 0,
      fullAnalysisCount: (json['full_analysis_count'] as num?)?.toInt() ?? 0,
      totalReferenceDocuments:
          (json['total_reference_documents'] as num?)?.toInt() ?? 0,
      avgAiProbability: (json['avg_ai_probability'] as num?)?.toDouble(),
      avgSimilarityScore: (json['avg_similarity_score'] as num?)?.toDouble(),
      avgOriginalityScore: (json['avg_originality_score'] as num?)?.toDouble(),
      recentAnalyses: (json['recent_analyses'] as List<dynamic>? ?? [])
          .map((e) =>
              AnalysisHistoryItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
