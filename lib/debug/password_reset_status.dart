import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/shared_config.dart';

class PasswordResetStatusPage extends StatefulWidget {
  const PasswordResetStatusPage({super.key});

  @override
  State<PasswordResetStatusPage> createState() => _PasswordResetStatusPageState();
}

class _PasswordResetStatusPageState extends State<PasswordResetStatusPage> {
  Map<String, dynamic> statusData = {};
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkSystemStatus();
  }

  Future<void> _checkSystemStatus() async {
    setState(() => isLoading = true);
    
    try {
      final response = await http.get(
        Uri.parse('${SharedConfig.baseApiUrl}/test_password_reset.php'),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        setState(() {
          statusData = {
            'api_reachable': true,
            'response': response.body,
            'timestamp': DateTime.now().toString(),
          };
        });
      } else {
        setState(() {
          statusData = {
            'api_reachable': false,
            'error': 'HTTP ${response.statusCode}',
            'timestamp': DateTime.now().toString(),
          };
        });
      }
    } catch (e) {
      setState(() {
        statusData = {
          'api_reachable': false,
          'error': e.toString(),
          'timestamp': DateTime.now().toString(),
        };
      });
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        title: const Text('Password Reset System Status'),
        backgroundColor: const Color(0xFF347928),
        foregroundColor: const Color(0xFFFCCD2A),
      ),
      body: isLoading 
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              statusData['api_reachable'] == true 
                                ? Icons.check_circle 
                                : Icons.error,
                              color: statusData['api_reachable'] == true 
                                ? Colors.green 
                                : Colors.red,
                              size: 24,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'API Status',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          statusData['api_reachable'] == true 
                            ? 'Connected' 
                            : 'Not Connected',
                          style: TextStyle(
                            color: statusData['api_reachable'] == true 
                              ? Colors.green 
                              : Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (statusData['error'] != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Error: ${statusData['error']}',
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'API URL',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          '${SharedConfig.baseApiUrl}/forgot-password.php',
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (statusData['response'] != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'System Test Results',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: SelectableText(
                              statusData['response'],
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Troubleshooting',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        const Text('If the system is not working:'),
                        const SizedBox(height: 8),
                        const Text('1. Run the deployment script'),
                        const Text('2. Update encryption keys'),
                        const Text('3. Configure email settings'),
                        const Text('4. Run database migration'),
                        const Text('5. Test the system'),
                        const SizedBox(height: 8),
                        const Text(
                          'See PASSWORD_RESET_SETUP.md for details',
                          style: TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: ElevatedButton.icon(
                    onPressed: _checkSystemStatus,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh Status'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF347928),
                      foregroundColor: const Color(0xFFFCCD2A),
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }
}
