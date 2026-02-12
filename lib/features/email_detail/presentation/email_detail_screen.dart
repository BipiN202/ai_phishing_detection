import 'package:flutter/material.dart';
import '../../../../core/models/scan_result.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../core/widgets/ui/neumorphic_button.dart';
import '../../../../services/email_fetch_service.dart';

class EmailDetailScreen extends StatelessWidget {
  const EmailDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Get arguments
    final ScanResult email = ModalRoute.of(context)!.settings.arguments as ScanResult;
    final bool isSafe = email.isSafe;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(isSafe ? 'Reading Email' : 'Restricted Content'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: Theme.of(context).colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          // Background Gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isSafe
                    ? (Theme.of(context).brightness == Brightness.dark
                        ? [const Color(0xFF1A1B2E), const Color(0xFF252741)]
                        : [const Color(0xFFF0F2FA), const Color(0xFFDDE1F5)])
                    : [const Color(0xFF2E1A1A), const Color(0xFF412525)], // Red tint for Hazard
              ),
            ),
          ),
          
          SafeArea(
            child: Column(
              children: [
                // 1. RISK HEADER
                _buildRiskHeader(context, email),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 2. EMAIL METADATA (Glass)
                        GlassContainer(
                          borderRadius: 20,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                email.subject,
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                                    child: Text(email.sender[0].toUpperCase()),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(email.sender, style: const TextStyle(fontWeight: FontWeight.w600)),
                                        Text('To: Me', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    "${email.timestamp.hour}:${email.timestamp.minute.toString().padLeft(2,'0')}",
                                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 20),
                        
                        // 3. CONTENT BODY (Sandboxed)
                        // For Hazard mode, hide content by default for safety
                        _EmailBodySection(email: email, isSafe: isSafe),
                        
                        // 4. URLs Section (if any suspicious URLs)
                        if (!isSafe && email.suspiciousPhrases.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          _SuspiciousUrlsSection(urls: email.suspiciousPhrases),
                        ],
                        
                        // 5. Risk Explanation
                        if (!isSafe && email.riskFactors.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          _RiskExplanationSection(riskFactors: email.riskFactors),
                        ],
                      ],
                    ),
                  ),
                ),
                
                // 4. ACTION BAR
                _buildActionBar(context, email),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRiskHeader(BuildContext context, ScanResult email) {
    final color = email.isSafe ? Colors.green : Colors.red;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border(bottom: BorderSide(color: color.withOpacity(0.2))),
      ),
      child: Row(
        children: [
          Icon(email.isSafe ? Icons.check_circle : Icons.warning, color: color),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                email.isSafe ? 'SAFET CHECK PASSED' : 'SUSPICIOUS CONTENT',
                style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1),
              ),
              Text(
                email.isSafe 
                    ? 'No risk factors detected.' 
                    : 'Risk Level: ${(email.confidence * 10).toStringAsFixed(1)}/10',
                style: TextStyle(color: color.withOpacity(0.8), fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar(BuildContext context, ScanResult email) {
    final bool isSafe = email.isSafe;
    return GlassContainer(
      borderRadius: 0, // Fill width
      padding: const EdgeInsets.all(16),
      opacity: 0.9,
      child: SafeArea(
        top: false,
        child: Row(
          children: isSafe 
            ? [
                Expanded(child: _actionButton(context, Icons.reply, 'Reply', () {})),
                const SizedBox(width: 12),
                Expanded(child: _actionButton(context, Icons.forward, 'Forward', () {})),
                const SizedBox(width: 12),
                Expanded(child: _actionButton(context, Icons.delete_outline, 'Delete', () async {
                  // Show confirmation dialog
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Delete Email'),
                      content: const Text('Move this email to trash?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Delete', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true && context.mounted) {
                    // Show loading
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Deleting email...')),
                    );

                    // Delete the email
                    final success = await EmailFetchService.instance.deleteEmail(email.id);
                    
                    if (context.mounted) {
                      if (success) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Email moved to trash')),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Failed to delete email'), backgroundColor: Colors.red),
                        );
                      }
                    }
                  }
                }, color: Colors.grey)),
              ]
            : [
                 Expanded(
                   child: NeumorphicButton(
                     onPressed: () async {
                       // Show confirmation dialog for hazardous email
                       final confirm = await showDialog<bool>(
                         context: context,
                         builder: (context) => AlertDialog(
                           title: const Row(
                             children: [
                               Icon(Icons.warning, color: Colors.red),
                               SizedBox(width: 8),
                               Text('Delete Threat'),
                             ],
                           ),
                           content: const Text('Permanently delete this suspicious email?'),
                           actions: [
                             TextButton(
                               onPressed: () => Navigator.pop(context, false),
                               child: const Text('Cancel'),
                             ),
                             TextButton(
                               onPressed: () => Navigator.pop(context, true),
                               child: const Text('DELETE', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                             ),
                           ],
                         ),
                       );

                       if (confirm == true && context.mounted) {
                         // Show loading
                         ScaffoldMessenger.of(context).showSnackBar(
                           const SnackBar(content: Text('Deleting threat...')),
                         );

                         // Delete the email (move to trash)
                         final success = await EmailFetchService.instance.deleteEmail(email.id);
                         
                         if (context.mounted) {
                           if (success) {
                             Navigator.pop(context);
                             ScaffoldMessenger.of(context).showSnackBar(
                               const SnackBar(
                                 content: Text('Threat deleted safely'),
                                 backgroundColor: Colors.green,
                               ),
                             );
                           } else {
                             ScaffoldMessenger.of(context).showSnackBar(
                               const SnackBar(
                                 content: Text('Failed to delete email'),
                                 backgroundColor: Colors.red,
                               ),
                             );
                           }
                         }
                       }
                     },
                     color: Colors.red,
                     borderRadius: 12,
                     child: const Row(
                       mainAxisAlignment: MainAxisAlignment.center,
                       children: [
                         Icon(Icons.delete_forever, color: Colors.white),
                         SizedBox(width: 8),
                         Text('DELETE NOW', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                       ],
                     ),
                   ),
                 ),
              ],
        ),
      ),
    );
  }

  Widget _actionButton(BuildContext context, IconData icon, String label, VoidCallback onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color ?? Theme.of(context).colorScheme.onSurface),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11, color: color ?? Theme.of(context).colorScheme.onSurface)),
          ],
        ),
      ),
    );
  }
}

// Stateful widget for email body with content reveal option
class _EmailBodySection extends StatefulWidget {
  final ScanResult email;
  final bool isSafe;

  const _EmailBodySection({required this.email, required this.isSafe});

  @override
  State<_EmailBodySection> createState() => _EmailBodySectionState();
}

class _EmailBodySectionState extends State<_EmailBodySection> {
  bool _contentRevealed = false;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      opacity: widget.isSafe ? 0.6 : 0.8,
      color: widget.isSafe ? null : Colors.black.withOpacity(0.1),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isSafe) ...[
            Text(
              widget.email.body,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
            ),
          ] else ...[
            // Hazard mode: hide content by default
            if (!_contentRevealed) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.visibility_off, color: Colors.red, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Content Hidden for Your Safety',
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This email contains suspicious content. Viewing it may expose you to phishing attempts.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.red.withOpacity(0.8),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Row(
                              children: [
                                Icon(Icons.warning, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Reveal Content?'),
                              ],
                            ),
                            content: const Text(
                              'Are you sure you want to view this suspicious content? '
                              'Do not click any links or download attachments.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text(
                                  'Show Anyway',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          setState(() => _contentRevealed = true);
                        }
                      },
                      icon: const Icon(Icons.visibility, color: Colors.red),
                      label: const Text(
                        'Show Content Anyway',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Content revealed
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber, color: Colors.orange, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Viewing suspicious content - Do not click links',
                        style: TextStyle(color: Colors.orange, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SelectableText(
                widget.email.body,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// Widget to display suspicious URLs as non-clickable text with warnings
class _SuspiciousUrlsSection extends StatelessWidget {
  final List<String> urls;

  const _SuspiciousUrlsSection({required this.urls});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      opacity: 0.8,
      color: Colors.red.withOpacity(0.05),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.link_off, color: Colors.red),
              const SizedBox(width: 8),
              Text(
                'Suspicious URLs Detected',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...urls.take(5).map((url) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.dangerous, color: Colors.red, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          url,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            color: Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )),
          if (urls.length > 5) ...[
            Text(
              '+ ${urls.length - 5} more suspicious URLs',
              style: TextStyle(
                fontSize: 12,
                color: Colors.red.withOpacity(0.7),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Widget to display risk explanation
class _RiskExplanationSection extends StatelessWidget {
  final List<String> riskFactors;

  const _RiskExplanationSection({required this.riskFactors});

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      borderRadius: 20,
      padding: const EdgeInsets.all(20),
      opacity: 0.8,
      color: Colors.orange.withOpacity(0.05),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.orange),
              const SizedBox(width: 8),
              Text(
                'Why This Email Is Suspicious',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...riskFactors.map((factor) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ', style: TextStyle(color: Colors.orange)),
                    Expanded(
                      child: Text(
                        factor,
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}

