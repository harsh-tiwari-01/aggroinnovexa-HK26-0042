import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../providers/analysis_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/history_provider.dart';
import 'results_screen.dart';

class TextAnalysisScreen extends StatefulWidget {
  const TextAnalysisScreen({super.key});

  @override
  State<TextAnalysisScreen> createState() => _TextAnalysisScreenState();
}

class _TextAnalysisScreenState extends State<TextAnalysisScreen> {
  final _titleController = TextEditingController();
  final _textController = TextEditingController();

  String _mode = 'full';
  bool _includeLlmFeedback = true;
  bool _compareUserDocs = false;
  int? _selectedDocumentId;

  @override
  void initState() {
    super.initState();
    _textController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _textController.dispose();
    super.dispose();
  }

  int get _charCount => _textController.text.length;

  int get _wordCount {
    final trimmed = _textController.text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  Future<void> _pasteText() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      setState(() {
        _textController.text = data.text!;
        _selectedDocumentId = null;
      });
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard does not contain text.')),
      );
    }
  }

  void _clearText() {
    setState(() {
      _textController.clear();
      _selectedDocumentId = null;
    });
    context.read<AnalysisProvider>().clearUploadedDocument();
  }

  Future<void> _pickAndUploadDocument() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'docx'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to read selected file bytes.')),
        );
      }
      return;
    }

    if (!mounted) return;
    final provider = context.read<AnalysisProvider>();
    final doc = await provider.uploadDocument(
      filename: file.name,
      bytes: bytes,
      title: _titleController.text.trim().isNotEmpty
          ? _titleController.text.trim()
          : file.name,
    );

    if (doc != null && mounted) {
      setState(() {
        _selectedDocumentId = doc.id;
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = doc.title;
        }
        if (doc.content != null && doc.content!.isNotEmpty) {
          _textController.text = doc.content!;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Uploaded and extracted "${doc.title}"')),
      );
    }
  }

  Future<void> _analyze() async {
    final provider = context.read<AnalysisProvider>();
    final text = _textController.text.trim();
    if (text.isEmpty && _selectedDocumentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paste text or upload a document first.')),
      );
      return;
    }

    final result = await provider.runAnalysis(
      mode: _mode,
      text: _selectedDocumentId == null ? text : null,
      documentId: _selectedDocumentId,
      title: _titleController.text.trim().isNotEmpty
          ? _titleController.text.trim()
          : 'Untitled Analysis',
      includeLlmFeedback: _includeLlmFeedback,
      compareUserDocuments: _compareUserDocs,
    );

    if (result != null && mounted) {
      context.read<DashboardProvider>().loadStats();
      context.read<HistoryProvider>().loadHistory();
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ResultsScreen(result: result)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AnalysisProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Text & Document Analysis',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (provider.error != null) ...[
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade800),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        provider.error!,
                        style: TextStyle(color: Colors.red.shade800),
                      ),
                    ),
                    IconButton(
                      onPressed: provider.clearError,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Report Title (optional)',
                      hintText: 'e.g., Research Essay Draft 1',
                      prefixIcon: Icon(Icons.title),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: provider.isAnalyzing ? null : _pasteText,
                        icon: const Icon(Icons.content_paste),
                        label: const Text('Paste Text'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            (provider.isUploading || provider.isAnalyzing)
                                ? null
                                : _pickAndUploadDocument,
                        icon: provider.isUploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.upload_file),
                        label: const Text('Upload TXT / PDF / DOCX'),
                      ),
                      TextButton.icon(
                        onPressed: provider.isAnalyzing ? null : _clearText,
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                      ),
                    ],
                  ),
                  if (_selectedDocumentId != null) ...[
                    const SizedBox(height: 8),
                    Chip(
                      avatar: const Icon(Icons.check_circle, color: AppTheme.teal, size: 18),
                      label: Text(
                        'Linked document ID #$_selectedDocumentId (extracted text loaded below)',
                      ),
                      onDeleted: () => setState(() => _selectedDocumentId = null),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _textController,
                    minLines: 10,
                    maxLines: 18,
                    onChanged: (_) {
                      if (_selectedDocumentId != null) {
                        setState(() => _selectedDocumentId = null);
                      }
                    },
                    decoration: const InputDecoration(
                      alignLabelWithHint: true,
                      labelText: 'Submission Text',
                      hintText:
                          'Paste at least 50 characters of text to evaluate AI indicators, internal similarity, and writing quality...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$_wordCount words • $_charCount characters',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: Colors.blueGrey.shade700),
                      ),
                      if (_charCount > 0 && _charCount < 50)
                        Text(
                          'Minimum 50 characters required',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const Divider(height: 28),
                  Text(
                    'Analysis Mode',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'full',
                        label: Text('Full Analysis'),
                        icon: Icon(Icons.fact_check_outlined),
                      ),
                      ButtonSegment(
                        value: 'ai_detection',
                        label: Text('AI Indicators'),
                        icon: Icon(Icons.auto_awesome_outlined),
                      ),
                      ButtonSegment(
                        value: 'plagiarism',
                        label: Text('Similarity'),
                        icon: Icon(Icons.plagiarism_outlined),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (values) {
                      setState(() => _mode = values.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_mode != 'plagiarism')
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include optional Groq AI writing feedback'),
                      subtitle: const Text(
                        'Core NLP analysis still runs normally if Groq API is unconfigured.',
                      ),
                      value: _includeLlmFeedback,
                      onChanged: (v) => setState(() => _includeLlmFeedback = v),
                    ),
                  if (_mode != 'ai_detection')
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Also compare against my previous uploaded documents'),
                      subtitle: const Text(
                        'Compares against indexed reference documents plus your saved uploads.',
                      ),
                      value: _compareUserDocs,
                      onChanged: (v) => setState(() => _compareUserDocs = v),
                    ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: provider.isAnalyzing ? null : _analyze,
                    icon: provider.isAnalyzing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      provider.isAnalyzing
                          ? 'Running NLP Pipeline...'
                          : 'Analyze Content',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
