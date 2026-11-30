import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/utils/validators.dart';
import '../providers/dashboard_provider.dart';
import '../providers/reference_provider.dart';

class ReferencesScreen extends StatefulWidget {
  const ReferencesScreen({super.key});

  @override
  State<ReferencesScreen> createState() => _ReferencesScreenState();
}

class _ReferencesScreenState extends State<ReferencesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReferenceProvider>().loadReferences();
    });
  }

  Future<void> _uploadReferenceFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'pdf', 'docx'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    if (file.bytes == null || !mounted) return;

    final ok = await context.read<ReferenceProvider>().uploadReferenceFile(
          title: file.name,
          sourceName: 'Uploaded File',
          filename: file.name,
          bytes: file.bytes!,
        );
    if (ok && mounted) {
      context.read<DashboardProvider>().loadStats();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Indexed reference "${file.name}".')),
      );
    }
  }

  Future<void> _showAddTextDialog() async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final sourceCtrl = TextEditingController();
    final textCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Reference Text'),
        content: SizedBox(
          width: 460,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (v) => Validators.requiredField(v, 'Title'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: sourceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Source Name (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: textCtrl,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Reference Text (min 20 chars)',
                  ),
                  validator: (v) => (v == null || v.trim().length < 20)
                      ? 'Enter at least 20 characters.'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final ok = await context
                  .read<ReferenceProvider>()
                  .uploadReferenceText(
                    title: titleCtrl.text.trim(),
                    sourceName: sourceCtrl.text.trim(),
                    text: textCtrl.text.trim(),
                  );
              if (ok && ctx.mounted) {
                context.read<DashboardProvider>().loadStats();
                Navigator.pop(ctx);
              }
            },
            child: const Text('Index Reference'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final refs = context.watch<ReferenceProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Reference Corpus',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: refs.isLoading ? null : _uploadReferenceFile,
            icon: const Icon(Icons.upload_file),
            label: const Text('Upload File'),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: refs.isLoading ? null : _showAddTextDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Text'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Plagiarism and similarity comparisons run against the indexed reference documents listed below.',
                style: TextStyle(color: Colors.blueGrey.shade700),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (refs.error != null)
            Card(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  refs.error!,
                  style: TextStyle(color: Colors.red.shade800),
                ),
              ),
            ),
          if (refs.isLoading && refs.references.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (refs.references.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Center(
                  child: Text(
                    'No reference documents indexed yet. Upload a TXT/PDF/DOCX or paste reference text to enable internal similarity checks.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else
            ...refs.references.map(
              (r) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.library_books_outlined),
                  ),
                  title: Text(
                    r.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${r.wordCount} words • ${r.sentenceCount} indexed sentences • ${DateFormat.yMMMd().format(r.createdAt.toLocal())}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete reference',
                    onPressed: () async {
                      final ok = await refs.deleteReference(r.id);
                      if (ok && context.mounted) {
                        context.read<DashboardProvider>().loadStats();
                      }
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
