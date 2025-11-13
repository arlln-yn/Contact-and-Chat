import 'dart:convert';
import 'dart:io';
import 'package:chat_app/widgets/email_verification.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:chat_app/screens/landing_page.dart';
import 'package:chat_app/screens/login.dart';
import 'package:chat_app/widgets/user_image_picker.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_functions/firebase_functions.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class SignUp extends StatefulWidget {
  const SignUp({super.key});

  @override
  State<SignUp> createState() => _SignUpState();
}

class _SignUpState extends State<SignUp> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _retypePasswordController = TextEditingController();
  final _firebase = FirebaseAuth.instance;

  File? _selectedImage;
  bool _obscurePassword = true;
  bool _obscureRetypePassword = true;
  bool _isAuthenticating = false;

  // Real-time validation states
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _retypePasswordError;
  bool _usernameTouched = false;
  bool _emailTouched = false;
  bool _passwordTouched = false;
  bool _retypePasswordTouched = false;
  bool _isCheckingUsername = false;

  bool get _isFormValid {
    return _usernameTouched &&
        _emailTouched &&
        _passwordTouched &&
        _retypePasswordTouched &&
        _usernameError == null &&
        _emailError == null &&
        _passwordError == null &&
        _retypePasswordError == null &&
        !_isCheckingUsername &&
        _selectedImage != null;
  }

  // Debouncing timer for username checking
  Timer? _usernameDebounce;

  @override
  void initState() {
    super.initState();
    // Add listeners for real-time validation
    _usernameController.addListener(_validateUsernameRealtime);
    _emailController.addListener(_validateEmailRealtime);
    _passwordController.addListener(_validatePasswordRealtime);
    _retypePasswordController.addListener(_validateRetypePasswordRealtime);
  }

  @override
  void dispose() {
    _usernameDebounce?.cancel();
    _usernameController.removeListener(_validateUsernameRealtime);
    _emailController.removeListener(_validateEmailRealtime);
    _passwordController.removeListener(_validatePasswordRealtime);
    _retypePasswordController.removeListener(_validateRetypePasswordRealtime);
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _retypePasswordController.dispose();
    super.dispose();
  }

  Future<bool> _checkUsernameAvailability(String username) async {
    try {
      final trimmedUsername = username.trim().toLowerCase();

      if (trimmedUsername.isEmpty) return true;

      final functionUrl = '${dotenv.env['BASE_URL']}/checkUsername';

      final response = await http.post(
        Uri.parse(functionUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'username': trimmedUsername}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;

        return data['available'] ?? true;
      } else {
        return true; // Don't block user on errors
      }
    } catch (e) {
      return true; // Don't block user on network errors
    }
  }

  void _validateUsernameRealtime() async {
    if (!_usernameTouched) return;

    final value = _usernameController.text;

    // Cancel any existing timer
    _usernameDebounce?.cancel();

    // Basic validation (immediate feedback)
    if (value.isEmpty) {
      setState(() {
        _usernameError = 'Please enter a username';
        _isCheckingUsername = false;
      });
      return;
    }

    if (value.trim().length < 4) {
      setState(() {
        _usernameError = 'Username must be at least 4 characters';
        _isCheckingUsername = false;
      });
      return;
    }

    // Validate username format
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value.trim())) {
      setState(() {
        _usernameError =
            'Username can only contain letters, numbers, and underscores';
        _isCheckingUsername = false;
      });
      return;
    }

    // Show checking indicator immediately
    setState(() {
      _isCheckingUsername = true;
      _usernameError = null;
    });

    // Store the value being checked
    final usernameToCheck = value.trim().toLowerCase();

    // Wait 800ms after user stops typing before checking
    _usernameDebounce = Timer(const Duration(milliseconds: 800), () async {
      try {
        final isAvailable = await _checkUsernameAvailability(usernameToCheck);

        // Only update if still mounted and username hasn't changed
        if (mounted &&
            _usernameController.text.trim().toLowerCase() == usernameToCheck) {
          setState(() {
            _isCheckingUsername = false;
            if (!isAvailable) {
              _usernameError = 'Username is already taken';
            } else {
              _usernameError = null;
            }
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isCheckingUsername = false;
            _usernameError = null; // Don't show error on check failure
          });
        }
      }
    });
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
      } else if (value.trim().length < 8) {
        _passwordError = 'Password must be at least 8 characters';
      } else {
        _passwordError = null;
      }

      // Also revalidate retype password if it's been touched
      if (_retypePasswordTouched) {
        _validateRetypePasswordRealtime();
      }
    });
  }

  void _validateRetypePasswordRealtime() {
    if (!_retypePasswordTouched) return;

    setState(() {
      final value = _retypePasswordController.text;
      if (value.isEmpty) {
        _retypePasswordError = 'Please retype your password';
      } else if (value != _passwordController.text) {
        _retypePasswordError = 'Passwords do not match';
      } else {
        _retypePasswordError = null;
      }
    });
  }

void _handleSignUp() async {
  // Mark all fields as touched
  setState(() {
    _usernameTouched = true;
    _emailTouched = true;
    _passwordTouched = true;
    _retypePasswordTouched = true;
  });

  // Trigger validation
  _validateUsernameRealtime();
  _validateEmailRealtime();
  _validatePasswordRealtime();
  _validateRetypePasswordRealtime();

  // Wait for username check to complete
  while (_isCheckingUsername) {
    await Future.delayed(const Duration(milliseconds: 100));
  }

  if (!_formKey.currentState!.validate() ||
      _usernameError != null ||
      _emailError != null ||
      _passwordError != null ||
      _retypePasswordError != null) {
    return;
  }

  if (_selectedImage == null) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Please select a profile picture'),
        backgroundColor: Colors.red.shade400,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
    return;
  }

  setState(() {
    _isAuthenticating = true;
  });

  try {
    // Step 1: Create user in Firebase Auth
    final userCredentials = await _firebase.createUserWithEmailAndPassword(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
    );

    final uid = userCredentials.user!.uid;

    // Step 2: Upload profile image
    final storageRef = FirebaseStorage.instance
        .ref()
        .child('user_images')
        .child('$uid.jpg');

    await storageRef.putFile(_selectedImage!);
    final imageUrl = await storageRef.getDownloadURL();

    // Step 3: Firestore transaction to enforce unique username
    final usersCollection = FirebaseFirestore.instance.collection('users');

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      // Check if username already exists
      final query = await usersCollection
          .where('username', isEqualTo: _usernameController.text.trim())
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        throw Exception('Username already exists');
      }

      // If available, create user document
      final userDocRef = usersCollection.doc(uid);
      transaction.set(userDocRef, {
        'username': _usernameController.text.trim(),
        'email': _emailController.text.trim(),
        'image_url': imageUrl,
        'emailVerified': false,
      });
    });

    // Step 4: Send verification email
    await userCredentials.user!.sendEmailVerification();

    // Step 5: Sign out user
    await _firebase.signOut();

    // IMPORTANT: Stop loading BEFORE showing dialog
    if (mounted) {
      setState(() {
        _isAuthenticating = false;
      });

      // Small delay to ensure state is updated
      await Future.delayed(const Duration(milliseconds: 100));

      // Show verification dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => EmailVerificationDialog(
            email: _emailController.text.trim(),
            onBackToLogin: () {
              Navigator.of(ctx).pop(); // Close dialog
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (context) => const LoginScreen(),
                ),
              );
            },
          ),
        );
      }
    }
  } on FirebaseAuthException catch (error) {
    String errorMessage = 'Registration failed.';

    if (error.code == 'email-already-in-use') {
      errorMessage = 'This email is already registered.';
    } else if (error.code == 'weak-password') {
      errorMessage = 'Password is too weak.';
    } else if (error.code == 'invalid-email') {
      errorMessage = 'Invalid email address.';
    } else if (error.message != null) {
      errorMessage = error.message!;
    }

    if (mounted) {
      setState(() {
        _isAuthenticating = false;
      });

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
    // Handle duplicate username or other errors
    if (mounted) {
      setState(() {
        _isAuthenticating = false;
      });

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().contains('Username already exists')
              ? 'Username is already taken. Please choose another.'
              : 'An error occurred: ${error.toString()}'),
          backgroundColor: Colors.red.shade400,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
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
                        const SizedBox(height: 10),

                        // Create account text
                        const Text(
                          'Create Account',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF845EC2),
                            letterSpacing: -0.5,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'Sign up to get started',
                          style: TextStyle(
                            fontSize: 16,
                            color: const Color(0xFF4B4453).withOpacity(0.7),
                          ),
                        ),

                        const SizedBox(height: 30),

                        // Profile picture picker
                        UserImagePicker(
                          onPickedImage: (pickedImage) {
                            _selectedImage = pickedImage;
                          },
                        ),

                        const SizedBox(height: 30),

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
                              // Username field
                              TextFormField(
                                controller: _usernameController,
                                autocorrect: false,
                                enabled: !_isAuthenticating,
                                onChanged: (value) {
                                  if (!_usernameTouched) {
                                    setState(() {
                                      _usernameTouched = true;
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  color: Color(0xFF4B4453),
                                  fontSize: 16,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Username',
                                  labelStyle: TextStyle(
                                    color: const Color(0xFF4B4453)
                                        .withOpacity(0.5),
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.person_outlined,
                                    color: _usernameError != null &&
                                            _usernameTouched
                                        ? Colors.red
                                        : const Color(0xFF845EC2),
                                    size: 24,
                                  ),
                                  suffixIcon: _usernameTouched
                                      ? _isCheckingUsername
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: Padding(
                                                padding: EdgeInsets.all(12.0),
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Color(0xFF845EC2),
                                                ),
                                              ),
                                            )
                                          : Icon(
                                              _usernameError == null
                                                  ? Icons.check_circle
                                                  : Icons.error,
                                              color: _usernameError == null
                                                  ? Colors.green
                                                  : Colors.red,
                                              size: 20,
                                            )
                                      : null,
                                  enabledBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _usernameError != null &&
                                              _usernameTouched
                                          ? Colors.red
                                          : const Color(0xFF845EC2)
                                              .withOpacity(0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _usernameError != null &&
                                              _usernameTouched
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
                                      _usernameTouched ? _usernameError : null,
                                  errorStyle: const TextStyle(
                                    fontSize: 12,
                                    height: 0.8,
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter a username';
                                  }
                                  if (value.trim().length < 4) {
                                    return 'Username must be at least 4 characters';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 24),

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

                              const SizedBox(height: 24),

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
                                  if (value.trim().length < 8) {
                                    return 'Password must be at least 8 characters';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 24),

                              // Retype Password field
                              TextFormField(
                                controller: _retypePasswordController,
                                obscureText: _obscureRetypePassword,
                                enabled: !_isAuthenticating,
                                onChanged: (value) {
                                  if (!_retypePasswordTouched) {
                                    setState(() {
                                      _retypePasswordTouched = true;
                                    });
                                  }
                                },
                                style: const TextStyle(
                                  color: Color(0xFF4B4453),
                                  fontSize: 16,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'Retype Password',
                                  labelStyle: TextStyle(
                                    color: const Color(0xFF4B4453)
                                        .withOpacity(0.5),
                                    fontSize: 14,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.lock_outline,
                                    color: _retypePasswordError != null &&
                                            _retypePasswordTouched
                                        ? Colors.red
                                        : const Color(0xFF845EC2),
                                    size: 24,
                                  ),
                                  suffixIcon: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_retypePasswordTouched)
                                        Icon(
                                          _retypePasswordError == null
                                              ? Icons.check_circle
                                              : Icons.error,
                                          color: _retypePasswordError == null
                                              ? Colors.green
                                              : Colors.red,
                                          size: 20,
                                        ),
                                      IconButton(
                                        icon: Icon(
                                          _obscureRetypePassword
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
                                                  _obscureRetypePassword =
                                                      !_obscureRetypePassword;
                                                });
                                              },
                                      ),
                                    ],
                                  ),
                                  enabledBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _retypePasswordError != null &&
                                              _retypePasswordTouched
                                          ? Colors.red
                                          : const Color(0xFF845EC2)
                                              .withOpacity(0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  focusedBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(
                                      color: _retypePasswordError != null &&
                                              _retypePasswordTouched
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
                                  errorText: _retypePasswordTouched
                                      ? _retypePasswordError
                                      : null,
                                  errorStyle: const TextStyle(
                                    fontSize: 12,
                                    height: 0.8,
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please retype your password';
                                  }
                                  if (value != _passwordController.text) {
                                    return 'Passwords do not match';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 40),

                        // Sign Up Button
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
                                  onPressed:
                                      _isFormValid ? _handleSignUp : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _isFormValid
                                        ? const Color(0xFF845EC2)
                                        : Colors.grey.shade300,
                                    foregroundColor: _isFormValid
                                        ? Colors.white
                                        : Colors.grey.shade500,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    elevation: _isFormValid ? 4 : 0,
                                    shadowColor: _isFormValid
                                        ? const Color(0xFF845EC2)
                                            .withOpacity(0.4)
                                        : Colors.transparent,
                                    disabledBackgroundColor:
                                        Colors.grey.shade300,
                                    disabledForegroundColor:
                                        Colors.grey.shade500,
                                  ),
                                  child: const Text(
                                    'Sign up',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                        ),

                        const SizedBox(height: 24),

                        // Login prompt
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "Already have an account? ",
                              style: TextStyle(
                                color: const Color(0xFF4B4453).withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                            TextButton(
                              onPressed: _isAuthenticating
                                  ? null
                                  : () {
                                      Navigator.of(context).push(
                                          MaterialPageRoute(
                                              builder: (context) =>
                                                  const LoginScreen()));
                                    },
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 0),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Login',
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
