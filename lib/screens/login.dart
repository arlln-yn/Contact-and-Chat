import 'package:chat_app/screens/chat.dart';
import 'package:chat_app/screens/inbox.dart';
import 'package:chat_app/screens/landing_page.dart';
import 'package:chat_app/screens/reset_password.dart';
import 'package:chat_app/screens/sign_up.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _firebase = FirebaseAuth.instance;

  bool _obscurePassword = true;
  bool _isAuthenticating = false;

  // Real-time validation states
  String? _emailError;
  String? _passwordError;
  bool _emailTouched = false;
  bool _passwordTouched = false;

  @override
  void initState() {
    super.initState();
    // Add listeners for real-time validation
    _emailController.addListener(_validateEmailRealtime);
    _passwordController.addListener(_validatePasswordRealtime);
  }

  @override
  void dispose() {
    _emailController.removeListener(_validateEmailRealtime);
    _passwordController.removeListener(_validatePasswordRealtime);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _validateEmailRealtime() {
    if (!_emailTouched) return;

    setState(() {
      final value = _emailController.text;
      if (value.isEmpty) {
        _emailError = 'Please enter your email address';
      } else if (!value.contains('@')) {
        _emailError = 'Please enter a valid email address';
      } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
        _emailError = 'Please enter a valid email format';
      } else {
        _emailError = null;
      }
    });
  }

  void _validatePasswordRealtime() {
    if (!_passwordTouched) return;

    setState(() {
      final value = _passwordController.text;
      if (value.isEmpty) {
        _passwordError = 'Please enter your password';
      } else if (value.length < 6) {
        _passwordError = 'Password must be at least 6 characters';
      } else {
        _passwordError = null;
      }
    });
  }

  void _handleLogin() async {
    // Mark fields as touched
    setState(() {
      _emailTouched = true;
      _passwordTouched = true;
    });

    // Trigger validation
    _validateEmailRealtime();
    _validatePasswordRealtime();

    if (!_formKey.currentState!.validate() ||
        _emailError != null ||
        _passwordError != null) {
      return;
    }

    setState(() {
      _isAuthenticating = true;
    });

    try {
      // Sign in with Firebase
      final userCredentials = await _firebase.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Check if email is verified
      if (!userCredentials.user!.emailVerified) {
        // Sign out the user
        await _firebase.signOut();

        // IMPORTANT: Stop loading before showing dialog
        if (mounted) {
          setState(() {
            _isAuthenticating = false;
          });

          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Email Not Verified'),
              content: const Text(
                'Please verify your email address before logging in. Check your inbox for the verification link.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
                TextButton(
                  onPressed: () async {
                    // Resend verification email
                    try {
                      // Re-authenticate to get the user object
                      final creds = await _firebase.signInWithEmailAndPassword(
                        email: _emailController.text.trim(),
                        password: _passwordController.text.trim(),
                      );

                      await creds.user?.sendEmailVerification();
                      await _firebase.signOut(); // Sign out again after sending

                      if (mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Verification email sent!'),
                            backgroundColor: Colors.green.shade400,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error: ${e.toString()}'),
                            backgroundColor: Colors.red.shade400,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Resend Email'),
                ),
              ],
            ),
          );
        }
        return;
      }

      // Update Firestore verification status
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredentials.user!.uid)
          .update({'emailVerified': true});

      // Navigate to home screen
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (context) => const InboxScreen()),
        );
      }

      
    } on FirebaseAuthException catch (error) {
      // Handle specific Firebase Auth errors
      String errorMessage = 'Authentication failed.';

      if (error.code == 'user-not-found') {
        errorMessage = 'No user found with this email.';
      } else if (error.code == 'wrong-password') {
        errorMessage = 'Invalid credentials.';
      } else if (error.code == 'invalid-email') {
        errorMessage = 'Invalid credentials.';
      } else if (error.code == 'user-disabled') {
        errorMessage = 'This user account has been disabled.';
      } else if (error.message != null) {
        errorMessage = 'Invalid credentials.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );

        setState(() {
          _isAuthenticating = false;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${error.toString()}'),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );

        setState(() {
          _isAuthenticating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF7FF),
      body: SafeArea(
        child: Column(
          children: [
            // Back button
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new),
                    color: const Color(0xFF845EC2),
                    iconSize: 30,
                    onPressed: _isAuthenticating
                        ? null
                        : () {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (context) => const WelcomeScreen(),
                              ),
                            );
                          },
                  ),
                ),
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        const SizedBox(height: 20),

                        // Welcome back text
                        const Text(
                          'Welcome Back!',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF845EC2),
                            letterSpacing: -0.5,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'Login to continue',
                          style: TextStyle(
                            fontSize: 16,
                            color: const Color(0xFF4B4453).withOpacity(0.7),
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Input fields card
                        Container(
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    const Color(0xFF845EC2).withOpacity(0.08),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Email field
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                textCapitalization: TextCapitalization.none,
                                enabled: !_isAuthenticating,
                                onChanged: (value) {
                                  if (!_emailTouched) {
                                    setState(() {
                                      _emailTouched = true;
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  color: Color(0xFF4B4453),
                                  fontSize: 16,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Email',
                                  labelStyle: TextStyle(
                                    color: const Color(0xFF4B4453)
                                        .withOpacity(0.5),
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.person_outlined,
                                    color: _emailError != null && _emailTouched
                                        ? Colors.red
                                        : const Color(0xFF845EC2),
                                    size: 24,
                                  ),
                                  suffixIcon: _emailTouched
                                      ? Icon(
                                          _emailError == null
                                              ? Icons.check_circle
                                              : Icons.error,
                                          color: _emailError == null
                                              ? Colors.green
                                              : Colors.red,
                                          size: 20,
                                        )
                                      : null,
                                  enabledBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color:
                                          _emailError != null && _emailTouched
                                              ? Colors.red
                                              : const Color(0xFF845EC2)
                                                  .withOpacity(0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color:
                                          _emailError != null && _emailTouched
                                              ? Colors.red
                                              : const Color(0xFF845EC2),
                                      width: 2,
                                    ),
                                  ),
                                  errorBorder: const UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: Colors.red,
                                      width: 1.5,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  errorText: _emailTouched ? _emailError : null,
                                  errorStyle: const TextStyle(
                                    fontSize: 12,
                                    height: 0.8,
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter your email address';
                                  }
                                  if (!value.contains('@')) {
                                    return 'Please enter a valid email address';
                                  }
                                  if (!RegExp(
                                          r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                                      .hasMatch(value)) {
                                    return 'Please enter a valid email format';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 28),

                              // Password field
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                enabled: !_isAuthenticating,
                                onChanged: (value) {
                                  if (!_passwordTouched) {
                                    setState(() {
                                      _passwordTouched = true;
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  color: Color(0xFF4B4453),
                                  fontSize: 16,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  labelStyle: TextStyle(
                                    color: const Color(0xFF4B4453)
                                        .withOpacity(0.5),
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.lock_outline,
                                    color: _passwordError != null &&
                                            _passwordTouched
                                        ? Colors.red
                                        : const Color(0xFF845EC2),
                                    size: 24,
                                  ),
                                  suffixIcon: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_passwordTouched)
                                        Icon(
                                          _passwordError == null
                                              ? Icons.check_circle
                                              : Icons.error,
                                          color: _passwordError == null
                                              ? Colors.green
                                              : Colors.red,
                                          size: 20,
                                        ),
                                      IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                          color: const Color(0xFF845EC2)
                                              .withOpacity(0.6),
                                          size: 22,
                                        ),
                                        onPressed: _isAuthenticating
                                            ? null
                                            : () {
                                                setState(() {
                                                  _obscurePassword =
                                                      !_obscurePassword;
                                                });
                                              },
                                      ),
                                    ],
                                  ),
                                  enabledBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _passwordError != null &&
                                              _passwordTouched
                                          ? Colors.red
                                          : const Color(0xFF845EC2)
                                              .withOpacity(0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _passwordError != null &&
                                              _passwordTouched
                                          ? Colors.red
                                          : const Color(0xFF845EC2),
                                      width: 2,
                                    ),
                                  ),
                                  errorBorder: const UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: Colors.red,
                                      width: 1.5,
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  errorText:
                                      _passwordTouched ? _passwordError : null,
                                  errorStyle: const TextStyle(
                                    fontSize: 12,
                                    height: 0.8,
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter your password';
                                  }
                                  if (value.trim().length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              // Forgot password
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isAuthenticating
                                      ? null
                                      : () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const ResetPasswordScreen(),
                                            ),
                                          );
                                        },
                                  child: Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: const Color(0xFF845EC2)
                                          .withOpacity(0.8),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Login Button
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: _isAuthenticating
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFF845EC2),
                                  ),
                                )
                              : ElevatedButton(
                                  onPressed: _handleLogin,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF845EC2),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    elevation: 4,
                                    shadowColor: const Color(0xFF845EC2)
                                        .withOpacity(0.4),
                                  ),
                                  child: const Text(
                                    'Login',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                        ),

                        const SizedBox(height: 24),

                        // Sign up prompt
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Don't have an account? ",
                              style: TextStyle(
                                color: const Color(0xFF4B4453).withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                            TextButton(
                              onPressed: _isAuthenticating
                                  ? null
                                  : () {
                                      // Navigate to sign up screen
                                      Navigator.of(context)
                                          .push(MaterialPageRoute(
                                        builder: (ctx) => SignUp(),
                                      ));
                                    },
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Sign up',
                                style: TextStyle(
                                  color: Color(0xFF845EC2),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
