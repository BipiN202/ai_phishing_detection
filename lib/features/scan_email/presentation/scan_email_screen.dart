import 'package:flutter/material.dart';
import '../../../../core/widgets/ui/glass_container.dart';
import '../../../../core/widgets/ui/neumorphic_button.dart';

class ScanEmailScreen extends StatefulWidget {
  const ScanEmailScreen({super.key});

  @override
  State<ScanEmailScreen> createState() => _ScanEmailScreenState();
}

class _ScanEmailScreenState extends State<ScanEmailScreen> {
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String _result = '';
  bool _isLoading = false;
  bool _isInit = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isInit) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is String && args.isNotEmpty) {
        _emailController.text = args;
      }
      _isInit = false;
    }
  }

  void _scanEmail() async {
    if (_emailController.text.isEmpty) return;
    
    _focusNode.unfocus();
    setState(() {
      _isLoading = true;
      _result = '';
    });

    // Simulated scan
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      setState(() {
        _result = _emailController.text.toLowerCase().contains('urgent') || 
                 _emailController.text.toLowerCase().contains('click here')
            ? 'Phishing Detected'
            : 'Safe';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Scan Email'),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Analyze Suspicious Content',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Paste the email body below to check for phishing indicators.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 30),
                  
                  // Input Area
                  GlassContainer(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: TextField(
                      controller: _emailController,
                      focusNode: _focusNode,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Paste email here...',
                      ),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                  
                  const SizedBox(height: 30),
                  
                  // Action
                  Center(
                    child: SizedBox(
                      width: double.infinity,
                      child: NeumorphicButton(
                        onPressed: _isLoading ? () {} : _scanEmail,
                        borderRadius: 16,
                        color: Theme.of(context).colorScheme.primary,
                        child: _isLoading 
                           ? const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
                           : const Center(child: Text('ANALYZE CONTENTS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2))),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 40),
                  
                  // Result
                  if (_result.isNotEmpty)
                    GlassContainer(
                      width: double.infinity,
                      color: (_result == 'Safe' ? Colors.green : Colors.red).withOpacity(0.1),
                      child: Column(
                        children: [
                          Icon(
                            _result == 'Safe' ? Icons.check_circle : Icons.warning,
                            color: _result == 'Safe' ? Colors.green : Colors.red,
                            size: 40,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _result == 'Safe' ? 'No Threats Found' : 'Phishing Risk Detected',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _result == 'Safe' ? Colors.green : Colors.red,
                            ),
                          ),
                        ],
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

  @override
  void dispose() {
    _emailController.dispose();
    _focusNode.dispose();
    super.dispose();
  }
}
