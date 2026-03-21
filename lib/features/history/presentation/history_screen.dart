import 'package:flutter/material.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../database/local_db.dart';
import '../../../../services/hazard_api_service.dart';
import '../../../../services/inbox_api_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  // Using real data logic from previous mock implementation
  List<ScanResult> _scanHistory = [];
  List<ScanResult> _filteredHistory = [];
  bool _isLoading = true;
  String _query = '';
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);
    try {
      final scans = await LocalDB.instance.recentScans(limit: 50);
      final local = scans.map((s) => ScanResult.fromMap(s)).toList();
      final inboxRaw = await InboxApiService().getInbox();
      final hazardRaw = await HazardApiService().getHazardEmails();
      final remote = <ScanResult>[
        ...inboxRaw.map(ScanResult.fromInboxApi),
        ...hazardRaw.map(ScanResult.fromHazardApi),
      ];

      final merged = <String, ScanResult>{};
      for (final item in [...local, ...remote]) {
        final key = item.id.isEmpty
            ? '${item.sender}-${item.subject}-${item.timestamp.toIso8601String()}'
            : item.id;
        final existing = merged[key];
        if (existing == null || item.timestamp.isAfter(existing.timestamp)) {
          merged[key] = item;
        }
      }
      _scanHistory = merged.values.toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _applyFilters();
    } catch (e) {
      print('History Load Error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    final q = _query.trim().toLowerCase();
    _filteredHistory = _scanHistory.where((item) {
      final matchType = _filter == 'all' ||
          (_filter == 'safe' && item.isSafe) ||
          (_filter == 'threat' && !item.isSafe);
      if (!matchType) return false;
      if (q.isEmpty) return true;
      return item.subject.toLowerCase().contains(q) ||
          item.sender.toLowerCase().contains(q) ||
          item.snippet.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Scan History'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.delete_sweep, color: Theme.of(context).colorScheme.primary),
            onPressed: _clearHistory,
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background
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
            child: _isLoading 
                ? const Center(child: CircularProgressIndicator())
                : _filteredHistory.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: TextField(
                              onChanged: (v) {
                                setState(() {
                                  _query = v;
                                  _applyFilters();
                                });
                              },
                              decoration: InputDecoration(
                                hintText: 'Search by sender or subject',
                                prefixIcon: const Icon(Icons.search),
                                filled: true,
                                fillColor: Theme.of(context).colorScheme.surface.withAlpha(50),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                _chip('All', 'all'),
                                const SizedBox(width: 8),
                                _chip('Safe', 'safe'),
                                const SizedBox(width: 8),
                                _chip('Threat', 'threat'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Expanded(child: _buildHistoryList()),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.history,
            size: 80,
            color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.5),
          ),
          const SizedBox(height: 20),
          Text(
            'No scan history yet',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _chip(String label, String value) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _filter = value;
          _applyFilters();
        });
      },
    );
  }

  Widget _buildHistoryList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: _filteredHistory.length,
      itemBuilder: (context, index) {
        final result = _filteredHistory[index];
        final isSafe = result.isSafe;
        
        return Dismissible(
          key: Key(result.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.delete, color: Colors.red),
          ),
          onDismissed: (direction) {
            setState(() {
              _scanHistory.removeWhere((r) => r.id == result.id);
              _applyFilters();
            });
            LocalDB.instance.deleteScanById(result.id);
          },
          child: GestureDetector(
            onTap: () => Navigator.pushNamed(context, '/result', arguments: result),
            child: GlassContainer(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              borderRadius: 16,
              opacity: 0.5,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isSafe ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isSafe ? Icons.check_circle : Icons.warning,
                      color: isSafe ? Colors.green : Colors.red,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.subject,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          result.sender,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                             color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatTimestamp(result.timestamp),
                        style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Icon(Icons.chevron_right, size: 16, color: Theme.of(context).colorScheme.outline),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  void _clearHistory() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Clear History'),
        content: const Text('Are you sure you want to clear all scan history?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _scanHistory.clear();
                _applyFilters();
              });
              LocalDB.instance.clearScanHistory();
              Navigator.of(context).pop();
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
