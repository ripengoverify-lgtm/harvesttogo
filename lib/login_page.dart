import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'users/user_dashboard.dart';
import 'signup.dart';
import 'forgot_password.dart';
import 'mysql_auth_service.dart';
import 'admin/admin_dashboard.dart';
import 'services/user_service.dart';
import 'rememberme.dart';
import 'email_verification_screen.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  LoginScreenState createState() => LoginScreenState();
}

class LoginScreenState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isChecked = false;
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  List<Map<String, String>> _savedAccounts = [];
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _loadSavedAccounts();
    _initRememberMe();
    _emailController.addListener(() {
      if (_emailController.text.isEmpty && _savedAccounts.isNotEmpty) {
        setState(() => _showSuggestions = true);
      }
    });
  }

  Future<void> _initRememberMe() async {
    bool value = await getRememberMeValue();
    setState(() {
      _isChecked = value;
    });

    if (value) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? savedEmail = prefs.getString('email');
      String? savedPassword = prefs.getString('password');

      if (savedEmail != null) {
        _emailController.text = savedEmail;
      }
      if (savedPassword != null) {
        _passwordController.text = savedPassword;
      }
    }
  }

  Future<void> _loadSavedAccounts() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedAccountsJson = prefs.getStringList('saved_accounts');

    if (savedAccountsJson != null) {
      setState(() {
        _savedAccounts = savedAccountsJson.map((jsonStr) {
          List<String> parts = jsonStr.split('|||');
          return {
            'email': parts[0],
            'password': parts.length > 1 ? parts[1] : '',
          };
        }).toList();
      });
    }
  }

  Future<void> _saveAccount(String email, String password) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _savedAccounts.removeWhere((account) => account['email'] == email);
    _savedAccounts.insert(0, {'email': email, 'password': password});
    if (_savedAccounts.length > 5) {
      _savedAccounts = _savedAccounts.sublist(0, 5);
    }
    List<String> savedAccountsJson = _savedAccounts.map((account) {
      return '${account['email']}|||${account['password']}';
    }).toList();
    await prefs.setStringList('saved_accounts', savedAccountsJson);
  }

  Future<void> _removeAccount(String email) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    setState(() {
      _savedAccounts.removeWhere((account) => account['email'] == email);
    });

    List<String> savedAccountsJson = _savedAccounts.map((account) {
      return '${account['email']}|||${account['password']}';
    }).toList();

    await prefs.setStringList('saved_accounts', savedAccountsJson);

    String? storedEmail = prefs.getString('email');
    if (storedEmail != null && storedEmail == email) {
      await prefs.remove('email');
      await prefs.remove('password');
      await prefs.setBool('remember_me', false);
      setState(() {
        _isChecked = false;
      });
    }
  }

  void _selectAccount(Map<String, String> account) {
    setState(() {
      _emailController.text = account['email'] ?? '';
      _passwordController.text = account['password'] ?? '';
      _showSuggestions = false;
      _isChecked = true;
    });
  }

  Future<void> _signInWithEmailAndPassword() async {
    setState(() => _isLoading = true);

    try {
      Map<String, dynamic>? result = await MySQLAuthService().loginUser(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      if (result != null && result['error'] == null) {
        final status = result['status']?.toString() ?? '';
        if (status == 'pending') {
          if (mounted) {
            await showDialog(
              context: context,
              barrierDismissible: false,
              builder: (BuildContext context) {
                return Dialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Color(0xFF347928).withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: Color(0xFF347928).withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.mark_email_unread_rounded,
                                  size: 35,
                                  color: Color(0xFF347928),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Account Pending Verification',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF347928),
                            fontFamily: 'Roboto',
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Your account is not yet verified. Please verify your email to continue.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.black87,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EmailVerificationScreen(
                                  email: _emailController.text.trim(),
                                  userId: int.parse(result['id']?.toString() ??
                                      result['user_id']?.toString() ??
                                      '0'),
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF347928),
                            minimumSize: const Size(double.infinity, 45),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(
                                color: Color(0xFFFCCD2A),
                                width: 2,
                              ),
                            ),
                          ),
                          child: const Text(
                            'Verify Email',
                            style: TextStyle(
                              fontSize: 16,
                              color: Color(0xFFFCCD2A),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          }
          return;
        }

        debugPrint("Login result: ");
        debugPrint(result.toString());
        MySQLAuthService.userData = result;

        if (_isChecked) {
          await _saveAccount(
            _emailController.text.trim(),
            _passwordController.text.trim(),
          );

          SharedPreferences prefs = await SharedPreferences.getInstance();
          await prefs.setBool('remember_me', true);
          await prefs.setString('email', _emailController.text.trim());
          await prefs.setString('password', _passwordController.text.trim());
        } else {
          SharedPreferences prefs = await SharedPreferences.getInstance();
          await prefs.setBool('remember_me', false);
          await prefs.remove('email');
          await prefs.remove('password');
        }

        String userId =
            result['id']?.toString() ?? result['user_id']?.toString() ?? '';
        String role = result['role']?.toString() ?? '0';
        await UserService.login(userId, role);

        int roleInt = result['role'];
        if (roleInt == 0) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const UserDash()),
            );
          }
        } else if (roleInt == 1) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => AdminDashboard(
                  userRole: roleInt,
                  userData: {
                    'id': result['user_id'],
                    'email': result['email'],
                    'firstName': result['firstname'],
                    'lastName': result['lastname'],
                    'role': result['role'],
                    'status': result['status'],
                  },
                ),
              ),
            );
          }
        }
      } else {
        if (mounted) {
          String errorMsg = result?['error'] ?? 'Invalid credentials.';
          if (errorMsg.toLowerCase().contains('verify') ||
              errorMsg.toLowerCase().contains('pending')) {
            errorMsg =
                'Please verify your email address first. Check your inbox for the verification code.';
          }
          _showSnackbar(errorMsg, Colors.red);
        }
      }
    } catch (e) {
      debugPrint("🔥 MySQL Auth Error: $e");
      String message = 'Invalid Log in Credentials. Please try again.';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showSnackbar(String message, Color color) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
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
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Responsive measurements
            final maxWidth = constraints.maxWidth;
            final isLargeScreen = maxWidth > 600;
            final formWidth = isLargeScreen ? 500.0 : maxWidth * 0.9;
            final logoHeight = isLargeScreen ? 100.0 : 80.0;
            final titleSize = isLargeScreen ? 32.0 : 26.0;
            final subTitleSize = isLargeScreen ? 16.0 : 14.0;
            final buttonHeight = isLargeScreen ? 56.0 : 48.0;
            final textFieldHeight = isLargeScreen ? 52.0 : 45.0;
            final padding = isLargeScreen ? 24.0 : 20.0;

            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(padding),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: formWidth),
                  child: Form(
                    key: _formKey,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: padding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Builder(
                            builder: (context) {

                              return Center(
                                child: Column(
                                  children: [
                                    Image.asset("assets/logo2.png",
                                        height: logoHeight),
                                    const SizedBox(height: 16),
                                    Text(
                                      "Welcome to Harvest To Go",
                                      style: TextStyle(
                                        fontSize: titleSize,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF347928),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      "Sign in to continue",
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF347928),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 32),
                          const Text("Email address or Phone number",
                              style: TextStyle(color: Color(0xFF347928))),
                          Stack(
                            children: [
                              TextFormField(
                                controller: _emailController,
                                decoration: InputDecoration(
                                  hintText: "Your email or phone number",
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: padding, vertical: textFieldHeight / 3),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your email or phone number';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text("Password",
                              style: TextStyle(color: Color(0xFF347928))),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: !_isPasswordVisible,
                            decoration: InputDecoration(
                              hintText: "Password",
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: padding, vertical: textFieldHeight / 3),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _isPasswordVisible
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                  color: const Color(0xFF347928),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isPasswordVisible = !_isPasswordVisible;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }
                              return null;
                            },
                          ),
                          Row(
                            children: [
                              RememberMe(
                                initialValue: _isChecked,
                                onChanged: (value) async {
                                  setState(() {
                                    _isChecked = value;
                                  });
                                  SharedPreferences prefs =
                                      await SharedPreferences.getInstance();
                                  await prefs.setBool('remember_me', value);
                                },
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (context) =>
                                            const ForgotPasswordScreen()),
                                  );
                                },
                                child: const Text("Forgot password?",
                                    style:
                                        TextStyle(color: Color(0xFF347928))),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _isLoading
                                  ? null
                                  : () {
                                      if (_formKey.currentState!.validate()) {
                                        _signInWithEmailAndPassword();
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFCCD2A),
                                padding: EdgeInsets.symmetric(vertical: buttonHeight / 3),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: _isLoading
                                  ? const CircularProgressIndicator()
                                  : const Text("Log in",
                                      style:
                                          TextStyle(color: Color(0xFF347928))),
                            ),
                          ),
                          Center(
                            child: TextButton(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          const SignUpScreen()),
                                );
                              },
                              child: const Text(
                                  "Don't have an account? Sign up",
                                  style: TextStyle(color: Color(0xFF347928))),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
