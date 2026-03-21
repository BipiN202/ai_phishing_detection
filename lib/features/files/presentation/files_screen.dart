import 'package:flutter/material.dart';

import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../services/files/safe_report_store.dart';

class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key});

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  bool _isLoading = true;
  bool _isGenerating = false;
  List<SafeReportFile> _reports = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final reports = await SafeReportStore.instance.listReports();
    if (!mounted) return;
    setState(() {
      _reports = reports;
      _isLoading = false;
    });
  }

  Future<void> _generate() async {
    setState(() => _isGenerating = true);
    try {
      final generated = await SafeReportStore.instance.generateSafeReport();
      if (!mounted) return;
      if (generated == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No safe scans found to generate a report.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Safe report downloaded to app-secure storage.')),
        );
        await _load();
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _openReadOnly(SafeReportFile file) async {
    final content = await SafeReportStore.instance.readReportContent(file.id);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(file.name),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(content),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Safe Files'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [const Color(0xFF1A1B2E), const Color(0xFF252741)]
                    : [const Color(0xFFF0F2FA), const Color(0xFFDDE1F5)],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  GlassContainer(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Safe reports only',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Reports are stored in app-internal storage, read-only, and isolated from other phone files.',
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _isGenerating ? null : _generate,
                          icon: _isGenerating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.download_rounded),
                          label: Text(_isGenerating ? 'Generating...' : 'Download Safe Report'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : _reports.isEmpty
                            ? const Center(child: Text('No downloaded safe reports yet.'))
                            : ListView.builder(
                                itemCount: _reports.length,
                                itemBuilder: (context, index) {
                                  final r = _reports[index];
                                  return GlassContainer(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    borderRadius: 16,
                                    child: ListTile(
                                      leading: const Icon(Icons.description_outlined),
                                      title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      subtitle: Text(
                                        'Read-only • ${r.bytes} bytes • ${r.createdAt.toLocal()}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: const Icon(Icons.visibility_outlined),
                                      onTap: () => _openReadOnly(r),
                                    ),
                                  );
                                },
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
