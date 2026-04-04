import 'package:flutter/material.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../database/local_db.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../services/inbox_api_service.dart';

class SafeInboxScreen extends StatefulWidget {
  const SafeInboxScreen({super.key});

  @override
  State<SafeInboxScreen> createState() => _SafeInboxScreenState();
}

class _SafeInboxScreenState extends State<SafeInboxScreen> {
  List<ScanResult> _emails = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSafeEmails();
  }

  Future<void> _loadSafeEmails() async {
    setState(() => _isLoading = true);
    final List<ScanResult> combined = [];

    // 1. Load from backend inbox (emails received via Mailhooks webhook that passed phishing check)
    final apiEmails = await InboxApiService().getInbox();
    for (final e in apiEmails) {
      final safeCandidate = ScanResult.fromInboxApi(e);
      if (safeCandidate.isSafe) combined.add(safeCandidate);
    }

    // 2. Add local scans marked Safe (from manual scan / history)
    final allScans = await LocalDB.instance.recentScans(limit: 50);
    final localSafe = allScans
        .map((s) => ScanResult.fromMap(s))
        .where((email) => email.isSafe)
        .toList();
    for (final e in localSafe) {
      if (!combined.any((x) => x.id == e.id)) combined.add(e);
    }

    // Sort by timestamp newest first
    combined.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    if (mounted) {
      setState(() {
        _emails = combined;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Safe Inbox'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Theme.of(context).colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          // 1. Background Gradient (Theme-aware)
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [const Color(0xFF1A1B2E), const Color(0xFF252741)]
                    : [const Color(0xFFF0F2FA), const Color(0xFFDDE1F5)],
              ),
            ),
          ),

          // 2. Decorative Blobs (Green tint for "Safe" feel)
          Positioned(
            top: -100,
            left: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.green.withOpacity(0.15),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.15),
                    blurRadius: 100,
                    spreadRadius: 40,
                  ),
                ],
              ),
            ),
          ),

          SafeArea(
            child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    const SizedBox(height: 60), // Space for AppBar
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _loadSafeEmails,
                        child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: _emails.length,
                        itemBuilder: (context, index) {
                          final email = _emails[index];
                          final riskPct = (email.confidence * 100).clamp(0, 100);
                          final explanation = email.riskFactors.isNotEmpty ? email.riskFactors.first : '';
                          return GestureDetector(
                            onTap: () => Navigator.pushNamed(context, '/email_detail', arguments: email),
                            child: GlassContainer(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              borderRadius: 20,
                              blur: 10,
                              opacity: 0.6,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.mark_email_read, color: Colors.green, size: 24),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                email.sender, 
                                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                                                overflow: TextOverflow.ellipsis,
                                              )
                                            ),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.green.withOpacity(0.15),
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  child: const Text(
                                                    'SAFE',
                                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.green),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  "${email.timestamp.hour}:${email.timestamp.minute.toString().padLeft(2,'0')}",
                                                  style: Theme.of(context).textTheme.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          email.subject, 
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              'Risk: ${riskPct.toStringAsFixed(0)}%',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w800),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                explanation.isNotEmpty ? explanation : email.snippet,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context).textTheme.bodySmall,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  ],
              ),
          ),
        ],
      ),
    );
  }
}
