import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../services/mail/mail_unified_manager.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../database/local_db.dart';
import '../../../../core/widgets/ui/glass_container.dart';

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
    final allScans = await LocalDB.instance.recentScans(limit: 50);
    // Filter locally for Threats
    final hazards = allScans
        .map((s) => ScanResult.fromMap(s))
        .where((email) => !email.isSafe)
        .toList();

    if (hazards.isEmpty) {
        hazards.add(ScanResult.mockPhishing());
    }

    if (mounted) {
      setState(() {
        _emails = hazards;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('HAZARD ZONE', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, letterSpacing: 2)),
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
                                        child: const Text('RISK', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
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
