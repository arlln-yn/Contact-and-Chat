import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _firebase = FirebaseAuth.instance;

  bool _isSending = false;
  String? _emailError;
  bool _emailTouched = false;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_validateEmailRealtime);
  }

  @override
  void dispose() {
    _emailController.removeListener(_validateEmailRealtime);
    _emailController.dispose();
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

  Future<void> _handleResetPassword() async {
    setState(() {
      _emailTouched = true;
    });

    _validateEmailRealtime();

    if (!_formKey.currentState!.validate() || _emailError != null) {
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      await _firebase.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );

      if (mounted) {
        // Show success dialog
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Icon(
              Icons.mark_email_read_outlined,
              color: Color(0xFF845EC2),
              size: 64,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Check Your Email',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF845EC2),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'We\'ve sent a password reset link to',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: const Color(0xFF4B4453).withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _emailController.text.trim(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4B4453),
                  ),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF845EC2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'Back to Login',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } on FirebaseAuthException catch (error) {
      String errorMessage = 'Failed to send reset email.';

      if (error.code == 'user-not-found') {
        errorMessage = 'No account found with this email address.';
      } else if (error.code == 'invalid-email') {
        errorMessage = 'Invalid email address.';
      } else if (error.code == 'too-many-requests') {
        errorMessage = 'Too many requests. Please try again later.';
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
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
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
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new),
                  color: const Color(0xFF845EC2),
                  iconSize: 30,
                  onPressed: _isSending
                      ? null
                      : () => Navigator.of(context).pop(),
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
                        const SizedBox(height: 40),

                        // Title
                        const Text(
                          'Reset Password',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF845EC2),
                            letterSpacing: -0.5,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Description
                        Text(
                          'Enter your email address to receive a link to reset your password.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: const Color(0xFF4B4453).withOpacity(0.7),
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 60),

                        // Email Input Card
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
                            children: [
                              // Email field
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                textCapitalization: TextCapitalization.none,
                                enabled: !_isSending,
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
                                  labelText: 'Email address',
                                  labelStyle: TextStyle(
                                    color: const Color(0xFF4B4453)
                                        .withOpacity(0.5),
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.email_outlined,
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
                            ],
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: _isSending
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    color: Color(0xFF845EC2),
                                  ),
                                )
                              : ElevatedButton(
                                  onPressed: _handleResetPassword,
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
                                    'Send Reset Link',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                        ),

                        const SizedBox(height: 24),

                        // Back to login link
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Remember your password? ',
                              style: TextStyle(
                                color: const Color(0xFF4B4453).withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                            TextButton(
                              onPressed: _isSending
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Back to Login',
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