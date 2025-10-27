import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'services/email_verification_service.dart';
import 'config/shared_config.dart';
import 'models/barangay.dart';
import 'services/barangay_service.dart';
import 'email_verification_screen.dart';
import 'widgets/custom_dialog.dart';

// Custom input formatter for names (only letters, spaces, and hyphens)
class NameFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Remove all characters except letters, spaces, and hyphens
    String filtered = newValue.text.replaceAll(RegExp(r'[^a-zA-Z\s\-]'), '');

    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: filtered.length),
    );
  }
}

// Custom input formatter for mobile number
class MobileNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Remove all characters except numbers and spaces
    String filtered = newValue.text.replaceAll(RegExp(r'[^0-9\s]'), '');

    // Count only digits (exclude spaces)
    String digitsOnly = filtered.replaceAll(' ', '');

    // If digits exceed 11, truncate to 11 digits
    if (digitsOnly.length > 11) {
      // Find the position where we should stop to have exactly 11 digits
      int digitCount = 0;
      String result = '';

      for (int i = 0; i < filtered.length && digitCount < 11; i++) {
        if (filtered[i] == ' ') {
          result += ' ';
        } else if (RegExp(r'[0-9]').hasMatch(filtered[i])) {
          result += filtered[i];
          digitCount++;
        }
      }
      filtered = result;
    }

    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: filtered.length),
    );
  }
}

// Removed duplicate SignupPage class since it's replaced by SignUpScreen

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isChecked = false;
  bool _isLoading = false;

  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController mobileNumberController = TextEditingController();

  List<Barangay> _barangays = [];
  Barangay? _selectedBarangay;
  bool _isLoadingBarangays = false;

  @override
  void initState() {
    super.initState();

    // Initialize the application configuration and load barangays
    _initializeConfig();
    _loadBarangays();
  }

  Future<void> _loadBarangays() async {
    try {
      setState(() => _isLoadingBarangays = true);
      final barangays = await BarangayService.getBarangays();
      setState(() {
        _barangays = barangays;
        _isLoadingBarangays = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingBarangays = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load barangays: $e')));
      }
    }
  }

  Future<void> _initializeConfig() async {
    try {
      // Load shared config from server
      await SharedConfig.loadFromServer();

      // Configure email service with the shared config
      EmailVerificationService.configureBaseUrl(SharedConfig.baseApiUrl);

      // Check connectivity to backend - commented out to avoid false warnings
      // final isConnected = await NetworkHelper.isBackendReachable(
      //   '${SharedConfig.baseApiUrl}/test_phpmailer.php'
      // );
      //
      // if (!isConnected && mounted) {
      //   ScaffoldMessenger.of(context).showSnackBar(
      //     SnackBar(
      //       content: Text('Unable to connect to the server. Some features may not work.'),
      //       duration: Duration(seconds: 5),
      //     )
      //   );
      // }
    } catch (e) {
      debugPrint('Configuration initialization error: $e');

      // Fallback to default configuration
      EmailVerificationService.configureBaseUrl(
        'https://harvesttogo.is-great.org/back',
      );
    }
  }

  @override
  void dispose() {
    // Dispose all focus nodes
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();

    // Dispose all controllers
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    firstNameController.dispose();
    lastNameController.dispose();
    mobileNumberController.dispose();
    super.dispose();
  }

  // Password strength validation
  bool _isPasswordStrong(String password) {
    bool hasMinLength = password.length >= 8;
    bool hasUppercase = password.contains(RegExp(r'[A-Z]'));
    bool hasLowercase = password.contains(RegExp(r'[a-z]'));
    bool hasNumber = password.contains(RegExp(r'[0-9]'));

    return hasMinLength && hasUppercase && hasLowercase && hasNumber;
  }

  // Step indicator builder methods
  Widget _buildStepIndicator(int step, String label) {
    final isActive = step == 1; // Only first step is active in signup screen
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
            fontSize: 12,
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

  // Password criteria state
  Map<String, bool> _passwordCriteria = {
    'length': false,
    'uppercase': false,
    'lowercase': false,
    'number': false,
  };
  bool _showCriteria = false;

  // Update password criteria as user types
  void _updatePasswordCriteria(String password) {
    setState(() {
      _passwordCriteria = {
        'length': password.length >= 8,
        'uppercase': password.contains(RegExp(r'[A-Z]')),
        'lowercase': password.contains(RegExp(r'[a-z]')),
        'number': password.contains(RegExp(r'[0-9]')),
      };
    });
  }

  Widget _buildCriteriaRow(String text, bool isMet) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle : Icons.cancel,
            color: isMet ? Colors.green : Colors.grey,
            size: 16,
          ),
          SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: isMet ? Colors.green : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> register() async {
    bool hasErrors = false;
    String errorMessage = '';

    // Check all fields and collect errors
    if (firstNameController.text.isEmpty) {
      errorMessage = 'First name is required';
      hasErrors = true;
    } else if (lastNameController.text.isEmpty) {
      errorMessage = 'Last name is required';
      hasErrors = true;
    } else if (emailController.text.isEmpty ||
        !RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(emailController.text)) {
      errorMessage = 'Please enter a valid email address';
      hasErrors = true;
    } else if (mobileNumberController.text.isEmpty ||
        mobileNumberController.text.replaceAll(' ', '').length != 11) {
      errorMessage = 'Please enter a valid 11-digit mobile number';
      hasErrors = true;
    } else if (_selectedBarangay == null) {
      errorMessage = 'Please select your barangay';
      hasErrors = true;
    } else if (!_formKey.currentState!.validate()) {
      errorMessage = 'Please check all fields are filled correctly';
      hasErrors = true;
    }

    if (hasErrors) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorMessage)));
      return;
    }

    if (!_isChecked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("You must agree to the Terms & Conditions")),
      );
      return;
    }

    if (!_isPasswordStrong(passwordController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Password must be at least 8 characters with uppercase, lowercase and number",
          ),
        ),
      );
      return;
    }

    if (passwordController.text != confirmPasswordController.text) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Passwords do not match")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Clean and format the data
      final userData = {
        'email': emailController.text.trim(),
        'password': passwordController.text,
        'confirm_password': confirmPasswordController.text,
        'firstname': firstNameController.text.trim(),
        'lastname': lastNameController.text.trim(),
        'mobile_number': mobileNumberController.text.replaceAll(' ', ''),
        'barangay_id': _selectedBarangay!.id.toString(),
        'status': 'pending',
      };

      debugPrint('Submitting registration data: ${jsonEncode(userData)}');

      final responseBody = await EmailVerificationService.registerUser(
        userData,
      );

      // Check if widget is still mounted before using BuildContext
      if (!mounted) return;

      if (responseBody['status'] == 'success') {
        // Navigate to verification screen
        if (!mounted) return;

        // Show a success dialog first
        await CustomDialogStyle.show(
          context: context,
          barrierDismissible: false,
          title: 'Registration Successful',
          content: const Text(
            'Your account has been created successfully.\n\nPlease verify your email address to complete the registration process.',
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
                Navigator.pop(context); // Close dialog
              },
            ),
          ],
        );

        // Replace current page with verification page
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (context) => EmailVerificationScreen(
                  email: emailController.text.trim(),
                  userId: responseBody['data']['user_id'],
                ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseBody['message'] ?? "Registration failed"),
          ),
        );
      }
    } catch (e) {
      // Check if widget is still mounted before using BuildContext
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Registration failed. Please try again.")),
      );
    } finally {
      // Only update state if widget is still mounted
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFFFFBE6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Color(0xFF347928)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Step indicator row
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildStepIndicator(1, 'Register'),
                  _buildStepConnector(false),
                  _buildStepIndicator(2, 'Verify'),
                ],
              ),
              SizedBox(height: 30),
              Text(
                "Create Account",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF347928),
                ),
              ),
              SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "First Name",
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                          textAlign: TextAlign.left,
                        ),
                        TextFormField(
                          controller: firstNameController,
                          decoration: InputDecoration(
                            hintText: "Enter first name",
                            hintStyle: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.6),
                              fontWeight: FontWeight.normal,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 1.0,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 1.0,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 2,
                              ),
                            ),
                            suffixText: '${firstNameController.text.length}/15',
                            suffixStyle: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.7),
                              fontSize: 12,
                            ),
                            counterText: '', // Hide the default counter
                          ),
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                          maxLength: 15,
                          inputFormatters: [
                            NameFormatter(), // Only letters, spaces, and hyphens allowed
                          ],
                          onChanged: (value) {
                            // Trigger rebuild to update counter
                            setState(() {});
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter your first name';
                            }
                            if (value.length > 15) {
                              return 'First name must be 15 characters or less';
                            }
                            if (!RegExp(r'^[a-zA-Z\s\-]+$').hasMatch(value)) {
                              return 'Only letters, spaces, and hyphens allowed';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 16), // Add spacing between fields
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Last Name",
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                          textAlign: TextAlign.left,
                        ),
                        TextFormField(
                          controller: lastNameController,
                          decoration: InputDecoration(
                            hintText: "Enter last name",
                            hintStyle: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.6),
                              fontWeight: FontWeight.normal,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 1.0,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 1.0,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 2,
                              ),
                            ),
                            suffixText: '${lastNameController.text.length}/15',
                            suffixStyle: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.7),
                              fontSize: 12,
                            ),
                            counterText: '', // Hide the default counter
                          ),
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                          maxLength: 15,
                          inputFormatters: [
                            NameFormatter(), // Only letters, spaces, and hyphens allowed
                          ],
                          onChanged: (value) {
                            // Trigger rebuild to update counter
                            setState(() {});
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter your last name';
                            }
                            if (value.length > 15) {
                              return 'Last name must be 15 characters or less';
                            }
                            if (!RegExp(r'^[a-zA-Z\s\-]+$').hasMatch(value)) {
                              return 'Only letters, spaces, and hyphens allowed';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 15),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Email",
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
              TextFormField(
                controller: emailController,
                decoration: InputDecoration(
                  hintText: "Enter your email",
                  hintStyle: TextStyle(
                    color: Color(0xFF347928).withOpacity(0.6),
                    fontWeight: FontWeight.normal,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928),
                      width: 1.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928),
                      width: 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Color(0xFF347928), width: 2),
                  ),
                ),
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontWeight: FontWeight.normal,
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                    return 'Enter a valid email';
                  }
                  if (!value.toLowerCase().endsWith('@gmail.com')) {
                    return 'Email must be a Gmail address (@gmail.com)';
                  }
                  return null;
                },
              ),
              SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Mobile Number",
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                        TextFormField(
                          controller: mobileNumberController,
                          decoration: InputDecoration(
                            hintText: "Enter mobile number",
                            hintStyle: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.6),
                              fontWeight: FontWeight.normal,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 1.0,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 1.0,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: Color(0xFF347928),
                                width: 2,
                              ),
                            ),
                            suffixText:
                                '${mobileNumberController.text.replaceAll(' ', '').length}/11',
                            suffixStyle: TextStyle(
                              color: Color(0xFF347928).withOpacity(0.7),
                              fontSize: 12,
                            ),
                          ),
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                          keyboardType: TextInputType.phone,
                          inputFormatters: [MobileNumberFormatter()],
                          onChanged: (value) {
                            setState(() {});
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter your mobile number';
                            }
                            final cleanValue = value.replaceAll(' ', '');
                            if (!RegExp(r'^[0-9]+$').hasMatch(cleanValue)) {
                              return 'Mobile number can only contain numbers and spaces';
                            }
                            if (cleanValue.length != 11) {
                              return 'Mobile number must be exactly 11 digits';
                            }
                            if (!cleanValue.startsWith('09')) {
                              return 'Mobile number must start with 09';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Barangay",
                          style: TextStyle(
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                        Container(
                          height: 56, // Match TextField height
                          child:
                              _isLoadingBarangays
                                  ? Center(
                                    child: CircularProgressIndicator(
                                      color: Color(0xFF347928),
                                    ),
                                  )
                                  : DropdownButtonFormField<Barangay>(
                                    value: _selectedBarangay,
                                    decoration: InputDecoration(
                                      hintText: "Select Barangay",
                                      hintStyle: TextStyle(
                                        color: Color(
                                          0xFF347928,
                                        ).withOpacity(0.6),
                                        fontWeight: FontWeight.normal,
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(
                                          color: Color(0xFF347928),
                                          width: 1.0,
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(
                                          color: Color(0xFF347928),
                                          width: 1.0,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: BorderSide(
                                          color: Color(0xFF347928),
                                          width: 2,
                                        ),
                                      ),
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 16,
                                      ),
                                    ),
                                    style: TextStyle(
                                      color: Color(0xFF347928),
                                      fontWeight: FontWeight.normal,
                                    ),
                                    items:
                                        _barangays.map((barangay) {
                                          return DropdownMenuItem<Barangay>(
                                            value: barangay,
                                            child: Text(
                                              barangay.barangayName,
                                              style: TextStyle(
                                                color: Color(0xFF347928),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                    onChanged: (Barangay? newValue) {
                                      setState(() {
                                        _selectedBarangay = newValue;
                                      });
                                    },
                                    validator: (value) {
                                      if (value == null) {
                                        return 'Please select a barangay';
                                      }
                                      return null;
                                    },
                                    icon: Icon(
                                      Icons.arrow_drop_down,
                                      color: Color(0xFF347928),
                                    ),
                                    isExpanded: true,
                                    menuMaxHeight: 300,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 15),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Password",
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
              TextFormField(
                controller: passwordController,
                focusNode: _passwordFocusNode,
                obscureText: !_isPasswordVisible,
                decoration: InputDecoration(
                  hintText: "Enter password",
                  hintStyle: TextStyle(
                    color: Color(0xFF347928).withOpacity(0.6),
                    fontWeight: FontWeight.normal,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928),
                      width: 1.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928),
                      width: 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Color(0xFF347928), width: 2),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _isPasswordVisible
                          ? Icons.visibility
                          : Icons.visibility_off,
                      color: Color(0xFF347928),
                    ),
                    onPressed:
                        () => setState(
                          () => _isPasswordVisible = !_isPasswordVisible,
                        ),
                  ),
                ),
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontWeight: FontWeight.normal,
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password is required';
                  }
                  if (!_isPasswordStrong(value)) {
                    return 'Password must meet all requirements';
                  }
                  return null;
                },
                onChanged: (value) {
                  _updatePasswordCriteria(value);
                  setState(() {
                    _showCriteria = true;
                  });
                },
                onTap: () {
                  setState(() {
                    _showCriteria = true;
                  });
                },
                onFieldSubmitted: (_) {
                  FocusScope.of(
                    context,
                  ).requestFocus(_confirmPasswordFocusNode);
                },
              ),
              if (_showCriteria) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCriteriaRow(
                        'At least 8 characters',
                        _passwordCriteria['length']!,
                      ),
                      _buildCriteriaRow(
                        'At least 1 uppercase letter',
                        _passwordCriteria['uppercase']!,
                      ),
                      _buildCriteriaRow(
                        'At least 1 lowercase letter',
                        _passwordCriteria['lowercase']!,
                      ),
                      _buildCriteriaRow(
                        'At least 1 number',
                        _passwordCriteria['number']!,
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: 15),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Confirm Password",
                  style: TextStyle(
                    color: Color(0xFF347928),
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
              TextFormField(
                controller: confirmPasswordController,
                obscureText: !_isConfirmPasswordVisible,
                decoration: InputDecoration(
                  hintText: "Confirm password",
                  hintStyle: TextStyle(
                    color: Color(0xFF347928).withOpacity(0.6),
                    fontWeight: FontWeight.normal,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928),
                      width: 1.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: Color(0xFF347928),
                      width: 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Color(0xFF347928), width: 2),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _isConfirmPasswordVisible
                          ? Icons.visibility
                          : Icons.visibility_off,
                      color: Color(0xFF347928),
                    ),
                    onPressed:
                        () => setState(
                          () =>
                              _isConfirmPasswordVisible =
                                  !_isConfirmPasswordVisible,
                        ),
                  ),
                ),
                style: TextStyle(
                  color: Color(0xFF347928),
                  fontWeight: FontWeight.normal,
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please confirm your password';
                  }
                  if (value != passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
              ),
              Row(
                children: [
                  GestureDetector(
                    onTap: () async {
                      final agreed = await showDialog<bool>(
                        context: context,
                        builder:
                            (context) => AlertDialog(
                              title: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Terms & Conditions',
                                    style: TextStyle(
                                      color: Color(0xFF347928),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 20,
                                      fontFamily: 'Roboto',
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Container(
                                    height: 2,
                                    color: Color(0xFF347928),
                                  ),
                                ],
                              ),
                              content: SingleChildScrollView(
                                child: Text(
                                  '''In compliance with Republic Act No. 10173, or the Data Privacy Act of 2012

By proceeding, you voluntarily agree and consent to the following:
1. I authorize this application to collect, store, and process my personal data, including but not limited to my name, email, birthday, contact number, and any data I upload such as fruit images and expense records.
2. I understand that my data will be used solely for legitimate purposes such as system usage, account verification, feature improvement, analytics, and personalized user experience.
3. I am aware that the system may utilize my device's camera and gallery to support image analysis features and that results generated are based on artificial intelligence and may not always be fully accurate.
4. I acknowledge that my data will be securely stored and handled with confidentiality, and will not be shared with third parties without my express consent, unless required by law.
5. I understand that I have the right to access, correct, or request deletion of my data, and to withdraw consent by contacting the system administrator.
6. I am fully aware of my rights under the Data Privacy Act of 2012 and consent freely, without duress or coercion.''',
                                  style: TextStyle(fontFamily: 'Roboto'),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed:
                                      () => Navigator.of(context).pop(false),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                    minimumSize: Size(100, 48),
                                  ),
                                  child: Text(
                                    'Cancel',
                                    style: TextStyle(
                                      color: Color(0xFF347928),
                                      fontFamily: 'Roboto',
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Color(0xFF347928),
                                    foregroundColor: Color(0xFFFCCD2A),
                                    side: BorderSide(
                                      color: Color(0xFFFCCD2A),
                                      width: 2,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                    minimumSize: Size(100, 48),
                                  ),
                                  onPressed:
                                      () => Navigator.of(context).pop(true),
                                  child: Text(
                                    'Agree',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Roboto',
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                      );
                      setState(() {
                        _isChecked = agreed == true;
                      });
                    },
                    child: Row(
                      children: [
                        Checkbox(
                          value: _isChecked,
                          onChanged: (_) async {
                            final agreed = await showDialog<bool>(
                              context: context,
                              builder:
                                  (context) => AlertDialog(
                                    title: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Terms & Conditions',
                                          style: TextStyle(
                                            color: Color(0xFF347928),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 20,
                                            fontFamily: 'Roboto',
                                          ),
                                        ),
                                        SizedBox(height: 8),
                                        Container(
                                          height: 2,
                                          color: Color(0xFF347928),
                                        ),
                                      ],
                                    ),
                                    content: SingleChildScrollView(
                                      child: Text(
                                        '''In compliance with Republic Act No. 10173, or the Data Privacy Act of 2012

By proceeding, you voluntarily agree and consent to the following:
1. I authorize this application to collect, store, and process my personal data, including but not limited to my name, email, birthday, contact number, and any data I upload such as fruit images and expense records.
2. I understand that my data will be used solely for legitimate purposes such as system usage, account verification, feature improvement, analytics, and personalized user experience.
3. I am aware that the system may utilize my device's camera and gallery to support image analysis features and that results generated are based on artificial intelligence and may not always be fully accurate.
4. I acknowledge that my data will be securely stored and handled with confidentiality, and will not be shared with third parties without my express consent, unless required by law.
5. I understand that I have the right to access, correct, or request deletion of my data, and to withdraw consent by contacting the system administrator.
6. I am fully aware of my rights under the Data Privacy Act of 2012 and consent freely, without duress or coercion.''',
                                        style: TextStyle(fontFamily: 'Roboto'),
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed:
                                            () => Navigator.of(
                                              context,
                                            ).pop(false),
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          minimumSize: Size(100, 48),
                                        ),
                                        child: Text(
                                          'Cancel',
                                          style: TextStyle(
                                            color: Color(0xFF347928),
                                            fontFamily: 'Roboto',
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Color(0xFF347928),
                                          foregroundColor: Color(0xFFFCCD2A),
                                          side: BorderSide(
                                            color: Color(0xFFFCCD2A),
                                            width: 2,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 24,
                                            vertical: 12,
                                          ),
                                          minimumSize: Size(100, 48),
                                        ),
                                        onPressed:
                                            () =>
                                                Navigator.of(context).pop(true),
                                        child: Text(
                                          'Agree',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Roboto',
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                            );
                            setState(() {
                              _isChecked = agreed == true;
                            });
                          },
                          activeColor: Color(0xFF347928),
                        ),
                        Text(
                          "I agree to the Terms & Conditions",
                          style: TextStyle(
                            decoration: TextDecoration.underline,
                            color: Color(0xFF347928),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFFFCCD2A),
                  padding: EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _isLoading ? null : register,
                child:
                    _isLoading
                        ? CircularProgressIndicator(color: Color(0xFF347928))
                        : Center(
                          child: Text(
                            "Sign Up",
                            style: TextStyle(
                              color: Color(0xFF347928),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
