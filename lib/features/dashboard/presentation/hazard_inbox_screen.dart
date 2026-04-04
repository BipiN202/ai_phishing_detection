import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../services/mail/mail_unified_manager.dart';
import '../../../../services/hazard_api_service.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../database/local_db.dart';

class HazardInboxScreen extends StatefulWidget {
  const HazardInboxScreen({super.key});

  @override
  State<HazardInboxScreen> createState() => _HazardInboxScreenState();
}

class _HazardInboxScreenState extends State<HazardInboxScreen> {
  List<ScanResult> _emails = [];
  bool _isLoading = true;

  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _loadHazardEmails();
    _subscription = MailUnifiedManager.instance.getInboxStream().listen((_) {
      _loadHazardEmails();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _loadHazardEmails() async {
    setState(() => _isLoading = true);
    final List<ScanResult> combined = [];
    
    // Fetch quarantined emails from backend API
    final hazardService = HazardApiService();
    final hazardData = await hazardService.getHazardEmails();
    
    // Convert to ScanResult objects
    for (final e in hazardData) {
      combined.add(ScanResult.fromHazardApi(e));
    }

    // Add local scans marked Hazard (from manual scan / history)
    final allScans = await LocalDB.instance.recentScans(limit: 50);
    final localHazard = allScans
        .map((s) => ScanResult.fromMap(s))
        .where((email) => !email.isSafe) // Anything suspicious or phishing
        .toList();
        
    for (final e in localHazard) {
      if (!combined.any((x) => x.id == e.id)) combined.add(e);
    }

    // Sort by timestamp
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
        title: const Text('UNSAFE MAIL', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, letterSpacing: 2)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.red),
      ),
      body: Stack(
        children: [
          // Background Gradient (Dark/Red for Hazard)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF2E1A1A), Color(0xFF1A1A1A)], 
              ),
            ),
          ),
          
          SafeArea(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator(color: Colors.red))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _emails.length,
                  itemBuilder: (context, index) {
                    final email = _emails[index];
                    final riskPct = (email.confidence * 100).clamp(0, 100);
                    final explanation = email.riskFactors.isNotEmpty ? email.riskFactors.first : '';
                    final lower = explanation.toLowerCase();
                    final tags = <String>[
                      if (lower.contains('impersonation')) 'IMPERSONATION',
                      if (lower.contains('urgent') || lower.contains('urgency')) 'URGENCY',
                      if (lower.contains('link') || lower.contains('url')) 'SUSPICIOUS LINK',
                    ];
                    return GestureDetector(
                      onTap: () => Navigator.pushNamed(context, '/email_detail', arguments: email),
                      child: GlassContainer(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        borderRadius: 16,
                        color: Colors.red.withOpacity(0.05),
                        opacity: 0.1,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.dangerous, color: Colors.red, size: 28),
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
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)
                                        )
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.red,
                                          borderRadius: BorderRadius.circular(4)
                                        ),
                                        child: Text('Risk: ${riskPct.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(email.subject, style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.white)),
                                  const SizedBox(height: 4),
                                  Text(
                                    email.snippet, 
                                    maxLines: 2, 
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.7)),
                                  ),
                                  if (tags.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: tags.map((t) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: Colors.red.withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(color: Colors.red.withOpacity(0.45)),
                                          ),
                                          child: Text(
                                            t,
                                            style: const TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.w800),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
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
        ],
      ),
    );
  }
}
