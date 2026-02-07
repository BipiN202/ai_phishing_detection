import 'package:flutter/material.dart';
import '../../../../database/local_db.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';

class DataAnalyticsScreen extends StatefulWidget {
  const DataAnalyticsScreen({super.key});

  @override
  State<DataAnalyticsScreen> createState() => _DataAnalyticsScreenState();
}

class _DataAnalyticsScreenState extends State<DataAnalyticsScreen> {
  int _totalScans = 0;
  int _safeCount = 0;
  int _threatCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    final scans = await LocalDB.instance.recentScans(limit: 100);
    final results = scans.map((s) => ScanResult.fromMap(s)).toList();
    
    // Demo data if empty
    if (results.isEmpty) {
      results.addAll([ScanResult.mockSafe(), ScanResult.mockPhishing(), ScanResult.mockPhishing()]);
    }

    if (mounted) {
      setState(() {
        _totalScans = results.length;
        _safeCount = results.where((e) => e.isSafe).length;
        _threatCount = results.where((e) => !e.isSafe).length;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Security Insights'),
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
                : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overview', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  
                  // GRID STATS
                  Row(
                    children: [
                      Expanded(child: _buildStatCard('Total Scans', '$_totalScans', Colors.blue)),
                      const SizedBox(width: 16),
                      Expanded(child: _buildStatCard('Threats Blocked', '$_threatCount', Colors.red)),
                    ],
                  ),
                  
                  const SizedBox(height: 30),
                  
                  // MOCK CHART
                  Text('Risk Distribution', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  GlassContainer(
                    height: 200,
                    width: double.infinity,
                    borderRadius: 24,
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.pie_chart, size: 100, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 30),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLegendItem(Colors.green, 'Safe Emails (${_calculatePercent(_safeCount)}%)'),
                              const SizedBox(height: 8),
                              _buildLegendItem(Colors.red, 'Phishing (${_calculatePercent(_threatCount)}%)'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),
                   
                  Text('Recent Trends', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  GlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    child: const Text('Phishing attempts have increased by 12% this week. Most threats mimic financial institutions.', style: const TextStyle(height: 1.5)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _calculatePercent(int count) {
     if (_totalScans == 0) return '0';
     return ((count / _totalScans) * 100).toInt().toString();
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return GlassContainer(
      padding: const EdgeInsets.all(20),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
           Text(value, style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color)),
           const SizedBox(height: 4),
           Text(label, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String text) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }
}
