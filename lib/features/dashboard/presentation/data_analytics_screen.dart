import 'package:flutter/material.dart';
import '../../../../database/local_db.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../services/api/model_accuracy_service.dart';
import '../../../../services/hazard_api_service.dart';
import '../../../../services/inbox_api_service.dart';

class DataAnalyticsScreen extends StatefulWidget {
  const DataAnalyticsScreen({super.key});

  @override
  State<DataAnalyticsScreen> createState() => _DataAnalyticsScreenState();
}

class _DataAnalyticsScreenState extends State<DataAnalyticsScreen> {
  int _safeCount = 0;
  int _threatCount = 0;
  ScanResult? _lastScan;
  ScanResult? _latestThreat;
  List<String> _insights = const [];
  ModelAccuracyMetrics? _modelMetrics;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);
    final scans = await LocalDB.instance.recentScans(limit: 100);
    final inboxRaw = await InboxApiService().getInbox();
    final hazardRaw = await HazardApiService().getHazardEmails();
    final modelMetrics = await ModelAccuracyService.instance.fetchAccuracyMetrics();
    final local = scans.map((s) => ScanResult.fromMap(s)).toList();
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
    final results = merged.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    
    if (mounted) {
      final safeCount = results.where((e) => e.isSafe).length;
      final threatCount = results.where((e) => !e.isSafe).length;
      final lastScan = results.isEmpty ? null : results.first;
      final latestThreat = results.where((e) => !e.isSafe).isEmpty
          ? null
          : results.firstWhere((e) => !e.isSafe);
      final insights = results.isEmpty
          ? <String>[
              'No scan history available yet.',
              'Run email scans to populate real insights and trend analysis.',
            ]
          : <String>[
              'Latest scan: ${lastScan?.subject ?? '(No Subject)'} from ${lastScan?.sender ?? 'Unknown'}.',
              if (latestThreat != null)
                'Latest threat flagged: ${latestThreat.subject} from ${latestThreat.sender}.'
              else
                'No threats have been flagged in available scan history.',
              'History source: local scans + synced inbox/hazard records.',
            ];

      setState(() {
        _safeCount = safeCount;
        _threatCount = threatCount;
        _lastScan = lastScan;
        _latestThreat = latestThreat;
        _insights = insights;
        _modelMetrics = modelMetrics;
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
                  
                  GlassContainer(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Latest Activity', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text(
                          _lastScan == null
                              ? 'No scan recorded yet.'
                              : '${_lastScan!.subject} — ${_lastScan!.sender}',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _latestThreat == null
                              ? 'Threat status: none detected in synced history.'
                              : 'Threat status: latest flagged "${_latestThreat!.subject}".',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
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
                          SizedBox(
                            width: 110,
                            height: 110,
                            child: CustomPaint(
                              painter: _DonutChartPainter(
                                safeRatio: (_safeCount + _threatCount) == 0
                                    ? 0.0
                                    : _safeCount / (_safeCount + _threatCount),
                                safeColor: Colors.green,
                                threatColor: Colors.red,
                                trackColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLegendItem(Colors.green, 'Safe emails'),
                              const SizedBox(height: 8),
                              _buildLegendItem(Colors.red, 'Phishing/suspicious'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),
                   
                  Text('Insights', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  GlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _insights
                          .map((item) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('• '),
                                    Expanded(child: Text(item, style: const TextStyle(height: 1.4))),
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
                  ),

                  const SizedBox(height: 30),

                  Text('AI Model Accuracy', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  _buildModelAccuracyCard(context),

                  const SizedBox(height: 30),

                  Text('About AI Model', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  GlassContainer(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(16),
                    child: const Text(
                      'This app uses a LightGBM-based phishing classifier with NLP features and URL risk signals. '
                      'It learns suspicious language patterns, urgency/threat wording, sender anomalies, and risky links '
                      'to classify emails as Safe, Suspicious, or Phishing.',
                      style: TextStyle(height: 1.45),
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

  Widget _buildLegendItem(Color color, String text) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildModelAccuracyCard(BuildContext context) {
    final m = _modelMetrics;
    if (m == null) {
      return const GlassContainer(
        borderRadius: 24,
        padding: EdgeInsets.all(16),
        child: Text('Model metrics unavailable right now.'),
      );
    }

    return GlassContainer(
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _metricTile('Accuracy', m.accuracyPercent)),
              const SizedBox(width: 12),
              Expanded(child: _metricTile('Precision', m.precisionPercent)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _metricTile('Recall', m.recallPercent)),
              const SizedBox(width: 12),
              Expanded(child: _metricTile('F1-score', m.f1ScorePercent)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Model: ${m.modelType}',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _techChip(
                context,
                'AUC-ROC',
                m.aucRoc.toStringAsFixed(3),
                infoText:
                    'AUC-ROC measures how well the model separates phishing from safe emails across all thresholds. Closer to 1.0 means better separation.',
              ),
              _techChip(
                context,
                'Threshold',
                m.threshold.toStringAsFixed(4),
                infoText:
                    'Threshold is the cut-off score used to decide whether an email is classified as phishing. Lower threshold is more sensitive, higher threshold is stricter.',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white.withAlpha(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(label),
        ],
      ),
    );
  }

  Widget _techChip(
    BuildContext context,
    String label,
    String value, {
    String? infoText,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.white.withAlpha(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: $value',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          if (infoText != null) ...[
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _showMetricInfo(context, label, infoText),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.info_outline, size: 14),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showMetricInfo(BuildContext context, String title, String infoText) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(infoText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final double safeRatio;
  final Color safeColor;
  final Color threatColor;
  final Color trackColor;

  _DonutChartPainter({
    required this.safeRatio,
    required this.safeColor,
    required this.threatColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width < size.height ? size.width : size.height) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final stroke = radius * 0.35;

    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, -1.5708, 6.2831, false, bg);

    final safeSweep = 6.2831 * safeRatio.clamp(0.0, 1.0);
    final safePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = safeColor;
    canvas.drawArc(rect, -1.5708, safeSweep, false, safePaint);

    final threatPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = threatColor;
    canvas.drawArc(rect, -1.5708 + safeSweep, 6.2831 - safeSweep, false, threatPaint);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.safeRatio != safeRatio ||
        oldDelegate.safeColor != safeColor ||
        oldDelegate.threatColor != threatColor ||
        oldDelegate.trackColor != trackColor;
  }
}
