import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../services/biometric_service.dart';

class BiometricScreen extends StatefulWidget {
  const BiometricScreen({super.key});

  @override
  State<BiometricScreen> createState() => _BiometricScreenState();
}

class _BiometricScreenState extends State<BiometricScreen> {
  final BiometricService _bioService = BiometricService();

  bool _isDeviceSupported = false;
  bool _canCheckBiometrics = false;
  List<BiometricType> _availableBiometrics = [];
  bool _isAuthenticated = false;
  String _authStatus = 'Not Authenticated';
  final List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    _checkHardwareCapabilities();
  }

  void _addLog(String message) {
    final timeStr = DateTime.now().toLocal().toString().split(' ')[1].substring(0, 8);
    setState(() {
      _logs.insert(0, '[$timeStr] $message');
    });
  }

  Future<void> _checkHardwareCapabilities() async {
    _addLog('Scanning hardware capabilities...');

    final isSupported = await _bioService.isDeviceSupported();
    final canCheck = await _bioService.canCheckBiometrics();
    final available = await _bioService.getAvailableBiometrics();

    if (mounted) {
      setState(() {
        _isDeviceSupported = isSupported;
        _canCheckBiometrics = canCheck;
        _availableBiometrics = available;
      });

      _addLog('Device hardware supported: $isSupported');
      _addLog('Enrolled sensors detected: $canCheck');
      _addLog('Sensor Types: ${available.isEmpty ? "None" : available.map((b) => b.name).join(', ')}');
    }
  }

  Future<void> _authenticate() async {
    _addLog('Triggering local authentication prompt...');
    setState(() {
      _authStatus = 'Authenticating...';
    });

    final success = await _bioService.authenticate(
      localizedReason: 'Please authenticate to access the AI Motion Dashboard',
    );

    if (mounted) {
      setState(() {
        _isAuthenticated = success;
        _authStatus = success ? 'Authenticated Successfully' : 'Authentication Failed';
      });

      _addLog('Authentication result: ${success ? "SUCCESS (Access Granted)" : "FAILED / CANCELLED"}');
    }
  }

  void _resetAuth() {
    setState(() {
      _isAuthenticated = false;
      _authStatus = 'Not Authenticated';
    });
    _addLog('Authentication state reset.');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryColor = Colors.teal;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Biometric Authentication'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _checkHardwareCapabilities,
            tooltip: 'Re-scan Hardware',
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Visual Authenticator Widget
          Expanded(
            flex: 4,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F0F0F) : Colors.grey.shade50,
              ),
              child: Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Glow indicator around fingerprint
                      GestureDetector(
                        onTap: _authenticate,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isAuthenticated
                                ? Colors.green.withOpacity(0.15)
                                : primaryColor.withOpacity(0.1),
                            border: Border.all(
                              color: _isAuthenticated ? Colors.green : primaryColor,
                              width: 3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _isAuthenticated
                                    ? Colors.green.withOpacity(0.3)
                                    : primaryColor.withOpacity(0.2),
                                blurRadius: 20,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Icon(
                            _isAuthenticated ? Icons.lock_open_rounded : Icons.fingerprint_rounded,
                            size: 80,
                            color: _isAuthenticated ? Colors.green : primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        _authStatus,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _isAuthenticated
                              ? Colors.green
                              : _authStatus.contains('Failed')
                                  ? Colors.red
                                  : primaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isAuthenticated
                            ? 'Secure session active. Tap icon to lock again.'
                            : 'Tap fingerprint icon above to authenticate.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      if (_isAuthenticated) ...[
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _resetAuth,
                          icon: const Icon(Icons.lock_rounded),
                          label: const Text('Lock Session'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey.shade700,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. Hardware Info & Logs Console
          Expanded(
            flex: 5,
            child: Container(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Diagnostics Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Compatibility Diagnostics',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: primaryColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: _isDeviceSupported ? Colors.green.shade800 : Colors.red.shade800,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _isDeviceSupported ? 'SUPPORTED' : 'UNSUPPORTED',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Info grid
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade800 : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                    ),
                    child: Column(
                      children: [
                        _buildDiagnosticRow(
                          'Hardware Biometrics Capable',
                          _isDeviceSupported ? 'Yes' : 'No',
                          _isDeviceSupported ? Colors.green : Colors.red,
                        ),
                        const Divider(height: 16),
                        _buildDiagnosticRow(
                          'Enrolled Biometrics Active',
                          _canCheckBiometrics ? 'Yes' : 'No',
                          _canCheckBiometrics ? Colors.green : Colors.amber,
                        ),
                        const Divider(height: 16),
                        _buildDiagnosticRow(
                          'Available Sensors',
                          _availableBiometrics.isEmpty
                              ? 'None Enrolled'
                              : _availableBiometrics.map((e) => e.name).join(', '),
                          _availableBiometrics.isEmpty ? Colors.amber : Colors.green,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Console log title
                  const Text(
                    'System Authentication Logs',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Log area
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _logs.isEmpty
                          ? const Center(
                              child: Text(
                                'No console logs generated.',
                                style: TextStyle(color: Colors.grey, fontFamily: 'monospace', fontSize: 12),
                              ),
                            )
                          : ListView.builder(
                              physics: const ClampingScrollPhysics(),
                              itemCount: _logs.length,
                              itemBuilder: (context, index) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 4.0),
                                  child: Text(
                                    _logs[index],
                                    style: TextStyle(
                                      color: _logs[index].contains('SUCCESS')
                                          ? Colors.greenAccent
                                          : _logs[index].contains('FAILED')
                                              ? Colors.redAccent
                                              : Colors.grey.shade300,
                                      fontFamily: 'monospace',
                                      fontSize: 11,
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
          ),
        ],
      ),
    );
  }

  Widget _buildDiagnosticRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        Text(
          value,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: valueColor),
        ),
      ],
    );
  }
}
