import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  // ignore: library_private_types_in_public_api
  _ForgotPasswordScreenState createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _verificationCodeController =
      TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _codeFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final FocusNode _confirmPasswordFocusNode = FocusNode();

  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _showCriteria = false;
  int _currentStep = 1; // 1: Enter email, 2: Enter code, 3: Reset password
  String _errorMessage = '';

  // Resend cooldown
  bool _canResend = true;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  Map<String, bool> _passwordCriteria = {
    'length': false,
    'uppercase': false,
    'lowercase': false,
    'number': false,
  };

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() {
      _updatePasswordCriteria(_passwordController.text);
    });

    _confirmPasswordController.addListener(() {
      setState(() {
        // Trigger a rebuild when confirm password changes to update matching status
        if (_confirmPasswordController.text.isNotEmpty) {
          _showCriteria = true;
        }
      });
    });

    // Check backend connectivity
    _checkBackendConnectivity();
  }

  Future<void> _checkBackendConnectivity() async {
    try {
      final url = 'https://harvesttogo.is-great.org/back/forgot-password.php';

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        debugPrint('Backend is reachable');
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'Server connection issue. Please try again later.';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Unable to connect to the server. Please check your network connection.';
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _verificationCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocusNode.dispose();
    _codeFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startResendCooldown() {
    setState(() {
      _canResend = false;
      _resendCooldown = 60; // 60 seconds = 1 minute
    });

    _cooldownTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      setState(() {
        if (_resendCooldown > 0) {
          _resendCooldown--;
        } else {
          _canResend = true;
          timer.cancel();
        }
      });
    });
  }

  void _updatePasswordCriteria(String password) {
    setState(() {
      _passwordCriteria = {
        'length': password.length >= 8,
        'uppercase': RegExp(r'[A-Z]').hasMatch(password),
        'lowercase': RegExp(r'[a-z]').hasMatch(password),
        'number': RegExp(r'\d').hasMatch(password),
      };
    });
  }

  bool _isPasswordStrong(String password) {
    return password.length >= 8 &&
        RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password);
  }

  void _showSnackBar(String message, bool isError) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _resendCode() async {
    if (!_canResend) {
      _showSnackBar(
        'Please wait $_resendCooldown seconds before resending',
        true,
      );
      return;
    }

    // For resending, we don't validate the form (especially not the code field)
    // We just use the email that was already entered
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final email = _emailController.text.trim();
      if (email.isEmpty) {
        _showSnackBar('Email is required', true);
        return;
      }

      final apiUrl = 'https://harvesttogo.is-great.org/back/forgot-password.php';
      debugPrint('Resending verification code to: $email');

      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {'email': email, 'action': 'request'},
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('Response received');

      if (response.statusCode == 200) {
        Map<String, dynamic> jsonData;
        try {
          jsonData = jsonDecode(response.body);

          if (jsonData['status'] == 'success') {
            _showSnackBar('Verification code resent to your email', false);
            _startResendCooldown(); // Start the cooldown timer
          } else {
            setState(() {
              _errorMessage = jsonData['message'] ?? 'Failed to resend code';
            });
            _showSnackBar(_errorMessage, true);
          }
        } catch (e) {
          setState(() {
            _errorMessage = 'Error processing server response';
          });
          _showSnackBar(
            'Error processing server response. Please try again.',
            true,
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Server error: ${response.statusCode}';
        });
        _showSnackBar('Server error: ${response.statusCode}', true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error. Please try again.';
      });
      _showSnackBar(
        'Network error. Please check your connection and try again.',
        true,
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _sendResetLink() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final email = _emailController.text.trim();
      // Use the correct base API URL
      final apiUrl = 'https://harvesttogo.is-great.org/back/forgot-password.php';
      debugPrint('Sending reset link request to: $apiUrl');

      // Try a direct HTTP POST request
      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {'email': email, 'action': 'request'},
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('Response received');

      if (response.statusCode == 200) {
        Map<String, dynamic> jsonData;
        try {
          jsonData = jsonDecode(response.body);

          if (jsonData['status'] == 'success') {
            _showSnackBar('Verification code sent to your email', false);
            setState(() {
              _currentStep = 2; // Move to verification code step
            });
            _startResendCooldown(); // Start the cooldown timer
            // Set focus to code field
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) {
                FocusScope.of(context).requestFocus(_codeFocusNode);
              }
            });
          } else {
            setState(() {
              _errorMessage =
                  jsonData['message'] ?? 'Failed to send reset link';
            });
            _showSnackBar(_errorMessage, true);
          }
        } catch (e) {
          setState(() {
            _errorMessage = 'Error processing server response';
          });
          _showSnackBar(
            'Error processing server response. Please try again.',
            true,
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Server error: ${response.statusCode}';
        });
        _showSnackBar('Server error: ${response.statusCode}', true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error. Please try again.';
      });
      _showSnackBar(
        'Network error. Please check your connection and try again.',
        true,
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _verifyCode() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final email = _emailController.text.trim();
      final code = _verificationCodeController.text.trim();
      final apiUrl = 'https://harvesttogo.is-great.org/back/forgot-password.php';

      debugPrint('Verifying code');
      // Use direct HTTP POST
      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {'email': email, 'code': code, 'action': 'verify'},
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('Response received');

      if (response.statusCode == 200) {
        Map<String, dynamic> jsonData;
        try {
          jsonData = jsonDecode(response.body);

          if (jsonData['status'] == 'success') {
            _showSnackBar('Code verified successfully', false);
            setState(() {
              _currentStep = 3; // Move to reset password step
            });
            // Set focus to password field
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) {
                FocusScope.of(context).requestFocus(_passwordFocusNode);
              }
            });
          } else {
            setState(() {
              _errorMessage =
                  jsonData['message'] ?? 'Invalid verification code';
            });
            _showSnackBar(_errorMessage, true);
          }
        } catch (e) {
          setState(() {
            _errorMessage = 'Error processing server response';
          });
          _showSnackBar(
            'Error processing server response. Please try again.',
            true,
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Server error: ${response.statusCode}';
        });
        _showSnackBar('Server error: ${response.statusCode}', true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error. Please try again.';
      });
      _showSnackBar(
        'Network error. Please check your connection and try again.',
        true,
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _resetPassword() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() {
        _errorMessage = 'Passwords do not match';
      });
      _showSnackBar('Passwords do not match', true);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final email = _emailController.text.trim();
      final code = _verificationCodeController.text.trim();
      final password = _passwordController.text;
      final apiUrl = 'https://harvesttogo.is-great.org/back/forgot-password.php';

      debugPrint('Resetting password');

      // Use direct HTTP POST
      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {
              'email': email,
              'code': code,
              'password': password,
              'action': 'reset',
            },
          )
          .timeout(const Duration(seconds: 15));

      debugPrint('Response received');

      if (response.statusCode == 200) {
        Map<String, dynamic> jsonData;
        try {
          jsonData = jsonDecode(response.body);

          if (jsonData['status'] == 'success') {
            _showSnackBar('Password reset successfully', false);
            // Navigate back to login screen
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) {
                Navigator.pop(context);
              }
            });
          } else {
            setState(() {
              _errorMessage = jsonData['message'] ?? 'Failed to reset password';
            });
            _showSnackBar(_errorMessage, true);
          }
        } catch (e) {
          setState(() {
            _errorMessage = 'Error processing server response';
          });
          _showSnackBar(
            'Error processing server response. Please try again.',
            true,
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Server error: ${response.statusCode}';
        });
        _showSnackBar('Server error: ${response.statusCode}', true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error. Please try again.';
      });
      _showSnackBar(
        'Network error. Please check your connection and try again.',
        true,
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Widget _buildPasswordCriteriaList() {
    return Visibility(
      visible: _showCriteria && _currentStep == 3,
      child: Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 15),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Password must contain:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF347928),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 10),
            _buildCriteriaItem(
              'At least 8 characters',
              _passwordCriteria['length']!,
            ),
            _buildCriteriaItem(
              'At least 1 uppercase letter',
              _passwordCriteria['uppercase']!,
            ),
            _buildCriteriaItem(
              'At least 1 lowercase letter',
              _passwordCriteria['lowercase']!,
            ),
            _buildCriteriaItem(
              'At least 1 number',
              _passwordCriteria['number']!,
            ),
            if (_confirmPasswordController.text.isNotEmpty)
              _buildCriteriaItem(
                'Passwords match',
                _passwordController.text == _confirmPasswordController.text,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCriteriaItem(String text, bool isValid) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isValid ? Color(0xFF347928) : Colors.transparent,
              border: Border.all(
                color: isValid ? Color(0xFF347928) : Colors.grey,
                width: 1.5,
              ),
            ),
            child: Center(
              child:
                  isValid
                      ? Icon(Icons.check, color: Colors.white, size: 16)
                      : null,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: isValid ? Color(0xFF347928) : Colors.grey[700],
              fontWeight: isValid ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int step, String label) {
    final isActive = _currentStep >= step;
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: isActive ? Color(0xFF347928) : Colors.grey[300],
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '$step',
              style: TextStyle(
                color: isActive ? Colors.white : Colors.grey[600],
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: isActive ? Color(0xFF347928) : Colors.grey[600],
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildStepConnector(bool isActive) {
    return Container(
      width: 40,
      height: 2,
      color: isActive ? Color(0xFF347928) : Colors.grey[300],
      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 15),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFFBE6), // Same background as login page
      appBar: AppBar(
        title: const Text(
          'Forgot Password',
          style: TextStyle(color: Color(0xFF347928)),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: Color(0xFF347928)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Step indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildStepIndicator(1, 'Email'),
                    _buildStepConnector(_currentStep > 1),
                    _buildStepIndicator(2, 'Verify'),
                    _buildStepConnector(_currentStep > 2),
                    _buildStepIndicator(3, 'Reset'),
                  ],
                ),
                const SizedBox(height: 30),

                // Email Step
                if (_currentStep == 1) ...[
                  Text(
                    'Enter your email address and we\'ll send you a verification code to reset your password.',
                    style: TextStyle(fontSize: 16, color: Color(0xFF347928)),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _emailController,
                    focusNode: _emailFocusNode,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      labelStyle: TextStyle(color: Color(0xFF347928)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Color(0xFF347928),
                          width: 2,
                        ),
                      ),
                      prefixIcon: Icon(Icons.email, color: Color(0xFF347928)),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your email';
                      }
                      if (!RegExp(
                        r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                      ).hasMatch(value)) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _sendResetLink,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFFFCCD2A),
                      foregroundColor: Color(0xFF347928),
                      side: BorderSide(color: Color(0xFF347928), width: 2),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child:
                        _isLoading
                            ? CircularProgressIndicator(
                              color: Color(0xFF347928),
                            )
                            : Text(
                              'Send Verification Code',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                  ),
                ],

                // Verification Code Step
                if (_currentStep == 2) ...[
                  Text(
                    'A verification code has been sent to ${_emailController.text}. Please enter the code below.',
                    style: TextStyle(fontSize: 16, color: Color(0xFF347928)),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _verificationCodeController,
                    focusNode: _codeFocusNode,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onChanged: (value) {
                      setState(() {}); // Trigger rebuild to update counter
                    },
                    decoration: InputDecoration(
                      labelText: 'Verification Code',
                      labelStyle: TextStyle(color: Color(0xFF347928)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Color(0xFF347928),
                          width: 2,
                        ),
                      ),
                      prefixIcon: Icon(Icons.lock, color: Color(0xFF347928)),
                      suffixText:
                          '${_verificationCodeController.text.length}/6',
                      suffixStyle: TextStyle(
                        color: Color(0xFF347928),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      counterText: '', // Hide default counter
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter the verification code';
                      }
                      if (value.length != 6) {
                        return 'Verification code must be exactly 6 digits';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                  // Verify Code and Resend Code in one row
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              (_isLoading || !_canResend) ? null : _resendCode,
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                _canResend ? Color(0xFF347928) : Colors.grey,
                            side: BorderSide(
                              color:
                                  _canResend ? Color(0xFF347928) : Colors.grey,
                              width: 2,
                            ),
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            _canResend
                                ? 'Resend Code'
                                : 'Resend ($_resendCooldown)',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _verifyCode,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFF347928),
                            foregroundColor: Color(0xFFFCCD2A),
                            side: BorderSide(
                              color: Color(0xFFFCCD2A),
                              width: 2,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child:
                              _isLoading
                                  ? CircularProgressIndicator(
                                    color: Color(0xFFFCCD2A),
                                  )
                                  : const Text(
                                    'Verify Code',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _currentStep = 1;
                        _canResend = true;
                        _resendCooldown = 0;
                        _cooldownTimer?.cancel();
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Color(0xFF347928),
                      side: BorderSide(color: Color(0xFF347928), width: 2),
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Back to Email',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],

                // Reset Password Step
                if (_currentStep == 3) ...[
                  Text(
                    'Create your new password',
                    style: TextStyle(fontSize: 16, color: Color(0xFF347928)),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _passwordController,
                    focusNode: _passwordFocusNode,
                    obscureText: !_showPassword,
                    decoration: InputDecoration(
                      labelText: 'New Password',
                      labelStyle: TextStyle(color: Color(0xFF347928)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Color(0xFF347928),
                          width: 2,
                        ),
                      ),
                      prefixIcon: Icon(Icons.lock, color: Color(0xFF347928)),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: Color(0xFF347928),
                        ),
                        onPressed: () {
                          setState(() {
                            _showPassword = !_showPassword;
                          });
                        },
                      ),
                    ),
                    onTap: () {
                      setState(() {
                        _showCriteria = true;
                      });
                    },
                    onChanged: (value) {
                      setState(() {
                        // Keep criteria visible during typing
                        _showCriteria = true;
                      });
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your new password';
                      }
                      if (!_isPasswordStrong(value)) {
                        return 'Password does not meet requirements';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: _confirmPasswordController,
                    focusNode: _confirmPasswordFocusNode,
                    obscureText: !_showConfirmPassword,
                    decoration: InputDecoration(
                      labelText: 'Confirm Password',
                      labelStyle: TextStyle(color: Color(0xFF347928)),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Color(0xFF347928),
                          width: 2,
                        ),
                      ),
                      prefixIcon: Icon(Icons.lock, color: Color(0xFF347928)),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _showConfirmPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: Color(0xFF347928),
                        ),
                        onPressed: () {
                          setState(() {
                            _showConfirmPassword = !_showConfirmPassword;
                          });
                        },
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        // Keep criteria visible during typing
                        _showCriteria = true;
                      });
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please confirm your password';
                      }
                      if (value != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),

                  _buildPasswordCriteriaList(),

                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _resetPassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFFFCCD2A),
                      foregroundColor: Color(0xFF347928),
                      side: BorderSide(color: Color(0xFF347928), width: 2),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child:
                        _isLoading
                            ? CircularProgressIndicator(
                              color: Color(0xFF347928),
                            )
                            : Text(
                              'Reset Password',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                  ),
                  const SizedBox(height: 15),
                  OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _currentStep = 2;
                        _showCriteria = false;
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Color(0xFF347928),
                      side: BorderSide(color: Color(0xFF347928), width: 2),
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Back to Verification',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],

                if (_errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red),
                    ),
                    child: Text(
                      _errorMessage,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
