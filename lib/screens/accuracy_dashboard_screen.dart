import 'package:flutter/material.dart';
import '../../services/api/model_accuracy_service.dart';

/// Screen to display AI model accuracy metrics
class AccuracyDashboardScreen extends StatefulWidget {
  const AccuracyDashboardScreen({Key? key}) : super(key: key);

  @override
  State<AccuracyDashboardScreen> createState() => _AccuracyDashboardScreenState();
}

class _AccuracyDashboardScreenState extends State<AccuracyDashboardScreen> {
  final _accuracyService = ModelAccuracyService.instance;
  ModelAccuracyMetrics? _metrics;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  Future<void> _loadMetrics() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final metrics = await _accuracyService.fetchAccuracyMetrics();
      setState(() {
        _metrics = metrics;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Model Accuracy'),
        backgroundColor: Colors.deepPurple,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadMetrics,
            tooltip: 'Refresh metrics',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, size: 64, color: Colors.red),
                      const SizedBox(height: 16),
                      Text('Error: $_error'),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadMetrics,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _buildDashboard(),
    );
  }

  Widget _buildDashboard() {
    if (_metrics == null) return const SizedBox();

    return RefreshIndicator(
      onRefresh: _loadMetrics,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main Accuracy Card
            _buildAccuracyCard(),
            const SizedBox(height: 20),

            // Metrics Grid
            _buildMetricsGrid(),
            const SizedBox(height: 20),

            // Model Info
            _buildModelInfo(),
            const SizedBox(height: 20),

            // Performance Indicator
            _buildPerformanceIndicator(),
          ],
        ),
      ),
    );
  }

  Widget _buildAccuracyCard() {
    final accuracy = _metrics!.accuracy;
    final accuracyPercent = accuracy * 100;

    Color getAccuracyColor() {
      if (accuracyPercent >= 99.5) return Colors.green;
      if (accuracyPercent >= 98.0) return Colors.blue;
      if (accuracyPercent >= 95.0) return Colors.orange;
      return Colors.red;
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [getAccuracyColor(), getAccuracyColor().withOpacity(0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          children: [
            const Text(
              'Current Model Accuracy',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _metrics!.accuracyPercent,
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _metrics!.modelType,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.5,
      children: [
        _buildMetricCard(
          'Precision',
          _metrics!.precisionPercent,
          Icons.precision_manufacturing,
          Colors.blue,
        ),
        _buildMetricCard(
          'Recall',
          _metrics!.recallPercent,
          Icons.find_in_page,
          Colors.purple,
        ),
        _buildMetricCard(
          'F1-Score',
          _metrics!.f1ScorePercent,
          Icons.analytics,
          Colors.teal,
        ),
        _buildMetricCard(
          'AUC-ROC',
          _metrics!.aucRoc.toStringAsFixed(4),
          Icons.show_chart,
          Colors.orange,
        ),
      ],
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModelInfo() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Model Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            _buildInfoRow('Model Type', _metrics!.modelType),
            _buildInfoRow('Training Date', _formatDate(_metrics!.trainingDate)),
            _buildInfoRow('Decision Threshold', _metrics!.threshold.toStringAsFixed(4)),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceIndicator() {
    final accuracy = _metrics!.accuracy * 100;

    String getPerformanceText() {
      if (accuracy >= 99.9) return '🎯 EXCELLENT - Target Achieved!';
      if (accuracy >= 99.5) return '✅ VERY GOOD - Near Target';
      if (accuracy >= 98.0) return '👍 GOOD - Above Average';
      return '⚠️ NEEDS IMPROVEMENT';
    }

    Color getPerformanceColor() {
      if (accuracy >= 99.9) return Colors.green;
      if (accuracy >= 99.5) return Colors.blue;
      if (accuracy >= 98.0) return Colors.orange;
      return Colors.red;
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: getPerformanceColor().withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              accuracy >= 99.9 ? Icons.check_circle : Icons.info_outline,
              color: getPerformanceColor(),
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                getPerformanceText(),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: getPerformanceColor(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String isoDate) {
    try {
      final date = DateTime.parse(isoDate);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      return isoDate;
    }
  }
}
