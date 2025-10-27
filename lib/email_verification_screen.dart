import 'package:flutter/material.dart';
import 'services/email_verification_service.dart';
import 'widgets/custom_dialog.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final int userId;

  const EmailVerificationScreen({
    Key? key,
    required this.email,
    required this.userId,
  }) : super(key: key);

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final _codeController = TextEditingController();
  bool _isLoading = false;
  bool _codeSent = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _sendVerificationCode() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final response = await EmailVerificationService.sendVerificationEmail(widget.email);
      if (!mounted) return;
      if (response['status'] == 'success' || response['success'] == true) {
        setState(() => _codeSent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Verification code sent to ${widget.email}',
              style: const TextStyle(fontFamily: 'Roboto'),
            ),
          ),
        );
      } else {
        final message = response['message'] ?? response['msg'] ?? 'Failed to send verification code';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              message,
              style: const TextStyle(fontFamily: 'Roboto'),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Failed to send verification code',
            style: TextStyle(fontFamily: 'Roboto'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_isLoading) return;
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Please enter the verification code')));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final response = await EmailVerificationService.verifyCode(widget.email, code);
      if (!mounted) return;
      if (response['status'] == 'success' || response['verified'] == true) {
        await CustomDialogStyle.show(
          context: context,
          title: 'Verification Successful',
          content: const Text(
            'Your email has been verified successfully. You can now log in to your account.',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 16,
              height: 1.5,
              color: Colors.black87,
            ),
          ),
          actions: [
            CustomDialogStyle.createButton(
              text: 'OK',
              onPressed: () {
                Navigator.of(context).pop(); // close dialog
                Navigator.of(context).pop(); // back to previous screen (e.g., login)
              },
            ),
          ],
        );
      } else {
        final message = response['message'] ?? response['msg'] ?? 'Invalid verification code';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to verify code')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF347928)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildStepIndicator(1, 'Register', false),
                    _buildStepConnector(true),
                    _buildStepIndicator(2, 'Verify', true),
                  ],
                ),
                const SizedBox(height: 36),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final screenWidth = MediaQuery.of(context).size.width;
                    final isSmallScreen = screenWidth < 600;
                    
                    final outerSize = isSmallScreen ? 90.0 : 110.0;
                    final innerSize = isSmallScreen ? 65.0 : 80.0;
                    final iconSize = isSmallScreen ? 35.0 : 45.0;
                    
                    return Container(
                      width: outerSize,
                      height: outerSize,
                      decoration: BoxDecoration(
                        color: Color(0xFF347928).withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: innerSize,
                          height: innerSize,
                          decoration: BoxDecoration(
                            color: Color(0xFF347928).withOpacity(0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(
                              Icons.mark_email_unread_rounded,
                              size: iconSize,
                              color: Color(0xFF347928),
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                ),
                const SizedBox(height: 24),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final screenWidth = MediaQuery.of(context).size.width;
                    final isSmallScreen = screenWidth < 600;
                    
                    return Text(
                      'Email Verification',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: isSmallScreen ? 24 : 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF347928),
                        fontFamily: 'Roboto',
                        letterSpacing: 0.3,
                        height: 1.2,
                      ),
                    );
                  }
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                  decoration: BoxDecoration(
                    color: Color(0xFF347928).withOpacity(0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Color(0xFF347928).withOpacity(0.08)),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF347928).withOpacity(0.03),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Color(0xFF347928).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.alternate_email_rounded,
                          size: 22,
                          color: Color(0xFF347928),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Verification code will be sent to:",
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF347928),
                                fontFamily: 'Roboto',
                                fontWeight: FontWeight.w400,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.email,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                                fontFamily: 'Roboto',
                                letterSpacing: 0.3,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFF347928).withOpacity(0.15), width: 1.5),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF347928).withOpacity(0.06),
                        blurRadius: 15,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enter Verification Code',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF347928),
                          fontFamily: 'Roboto',
                          letterSpacing: 0.3,
                        ),
                      ),
                      Container(
                        height: 3,
                        width: 280,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF347928),
                              Color(0xFF347928).withOpacity(0.3),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                        margin: const EdgeInsets.only(top: 4, bottom: 24),
                      ),
                      if (_codeSent) ...[
                        TextFormField(
                          controller: _codeController,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: 'Enter verification code',
                            hintStyle: TextStyle(
                              fontFamily: 'Roboto',
                              color: Color(0xFF347928).withOpacity(0.5),
                              fontWeight: FontWeight.w400,
                              fontSize: 15,
                            ),
                            filled: true,
                            fillColor: Color(0xFF347928).withOpacity(0.02),
                            contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: Color(0xFF347928).withOpacity(0.15), width: 1.5),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: Color(0xFF347928).withOpacity(0.15), width: 1.5),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFF347928), width: 1.5),
                            ),
                          ),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: Color(0xFF347928),
                            fontFamily: 'Roboto',
                          ),
                          onFieldSubmitted: (_) => _verifyCode(),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _sendVerificationCode,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFCCD2A),
                                  minimumSize: const Size(double.infinity, 52),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(color: Color(0xFF347928), width: 1.5),
                                  ),
                                  elevation: 0,
                                ),
                                child: _isLoading
                                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Color(0xFF347928), strokeWidth: 3))
                                    : const Text('Resend Code', style: TextStyle(color: Color(0xFF347928), fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Roboto', letterSpacing: 0.3)),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _verifyCode,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF347928),
                                  minimumSize: const Size(double.infinity, 52),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: const BorderSide(color: Color(0xFFFCCD2A), width: 1.5),
                                  ),
                                  elevation: 0,
                                ),
                                child: _isLoading
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                                    : const Text('Verify Code', style: TextStyle(color: Color(0xFFFCCD2A), fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Roboto', letterSpacing: 0.3)),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        ElevatedButton(
                          onPressed: _isLoading ? null : _sendVerificationCode,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFCCD2A),
                            minimumSize: const Size(double.infinity, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFF347928), width: 1.5),
                            ),
                            elevation: 0,
                          ),
                          child: _isLoading
                              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Color(0xFF347928), strokeWidth: 3))
                              : const Text('Send Verification Code', style: TextStyle(color: Color(0xFF347928), fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Roboto', letterSpacing: 0.3)),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 12.0),
                          child: Text(
                            "We'll send you a verification code to confirm your email address.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.7),
                              fontFamily: 'Roboto',
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    side: const BorderSide(color: Color(0xFF347928), width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Back to login',
                    style: TextStyle(
                      color: Color(0xFF347928),
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      fontFamily: 'Roboto',
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator(int step, String label, bool isActive) {
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF347928) : Colors.grey[300],
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '$step',
              style: TextStyle(
                color: isActive ? Colors.white : Colors.grey[600],
                fontWeight: FontWeight.bold,
                fontFamily: 'Roboto',
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: isActive ? const Color(0xFF347928) : Colors.grey[600],
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
            fontFamily: 'Roboto',
          ),
        ),
      ],
    );
  }

  Widget _buildStepConnector(bool isActive) {
    return Container(
      width: 40,
      height: 2,
      color: isActive ? const Color(0xFF347928) : Colors.grey[300],
      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 15),
    );
  }
}