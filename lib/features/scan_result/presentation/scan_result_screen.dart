import 'package:flutter/material.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../core/widgets/ui/neumorphic_button.dart';
import '../../../../core/widgets/ui/animated_ring.dart';

class ScanResultScreen extends StatelessWidget {
  const ScanResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final result = ModalRoute.of(context)!.settings.arguments as ScanResult;
    final isSafe = result.isSafe;
    
    // Determine Color
    final statusColor = isSafe 
        ? const Color(0xFF2ECC71) 
        : (result.riskLevel == RiskLevel.suspicious ? Colors.orange : const Color(0xFFE74C3C));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Theme.of(context).colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Scan Result', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        elevation: 0,
      ),
      body: Stack(
        children: [
          // Background Gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  statusColor.withOpacity(0.1),
                  Theme.of(context).scaffoldBackgroundColor,
                ],
              ),
            ),
          ),
          
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  
                  // 1. Circular Indicator
                  AnimatedRing(
                    isSafe: isSafe,
                    size: 200,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isSafe ? Icons.gpp_good : Icons.report_problem,
                          size: 60,
                          color: statusColor,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${(result.confidence * 100).toInt()}%',
                          style: TextStyle(
                            fontSize: 32, 
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                        Text(
                          'Confidence',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 30),
                  
                  // 2. Status Text
                  Text(
                    isSafe ? 'You are Protected' : 'Threat Detected',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.bold
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                     isSafe 
                      ? 'No phishing indicators found in this email.' 
                      : 'This email contains suspicious content.',
                     textAlign: TextAlign.center,
                     style: Theme.of(context).textTheme.bodyMedium,
                  ),

                  const SizedBox(height: 40),

                  // 3. Details Container
                  GlassContainer(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDetailRow(
                          context, 
                          Icons.email_outlined, 
                          'Subject', 
                          result.subject
                        ),
                        const Divider(height: 20),
                         _buildDetailRow(
                          context, 
                          Icons.person_outline, 
                          'Sender', 
                          result.sender
                        ),
                        const Divider(height: 20),
                         _buildDetailRow(
                          context, 
                          Icons.access_time, 
                          'Scanned', 
                          "${result.timestamp.hour}:${result.timestamp.minute.toString().padLeft(2, '0')}"
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // 4. Action Buttons
                  if (!isSafe) ...[
                     GlassContainer(
                       padding: const EdgeInsets.all(16),
                       color: Colors.red.withOpacity(0.05),
                       child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           const Text('Risk Factors:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                           const SizedBox(height: 10),
                           ...result.riskFactors.map((f) => Padding(
                             padding: const EdgeInsets.only(bottom: 4),
                             child: Row(
                               children: [
                                 const Icon(Icons.warning_amber, color: Colors.red, size: 16),
                                 const SizedBox(width: 8),
                                 Expanded(child: Text(f, style: const TextStyle(fontSize: 13))),
                               ],
                             ),
                           )),
                         ],
                       ),
                     ),
                     const SizedBox(height: 20),
                  ],

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            side: BorderSide(color: Theme.of(context).colorScheme.outline),
                          ),
                          child: const Text("Close"),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: NeumorphicButton(
                          onPressed: () {
                             // Handle "Delete" or "Quick Scan"
                             Navigator.pop(context);
                             Navigator.pushNamed(context, '/scan', arguments: result.body);
                          },
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: 16,
                          child: const Center(
                            child: Text(
                              "Quick Scan",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
