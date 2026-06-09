import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:ims/core/app_scaffold_messenger.dart';
import 'package:ims/core/legal/app_legal_urls.dart';
import 'package:ims/core/auth/auth_session_preferences.dart';
import 'package:ims/features/auth/data/user_firestore_service.dart';
import 'package:ims/features/auth/domain/user_designations.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final UserFirestoreService _userFirestore = UserFirestoreService();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String _designation = userDesignationOptions.first;
  bool _isLogin = true;
  bool _loading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _keepLoggedIn = true;

  @override
  void initState() {
    super.initState();
    _loadKeepLoggedIn();
  }

  Future<void> _loadKeepLoggedIn() async {
    final bool value = await AuthSessionPreferences.getKeepLoggedIn();
    if (mounted) {
      setState(() => _keepLoggedIn = value);
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String email = _emailController.text.trim();
    final String password = _passwordController.text.trim();
    final String confirm = _confirmController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _show('Email and password are required.');
      return;
    }
    if (!_isLogin && password != confirm) {
      _show('Passwords do not match.');
      return;
    }
    if (!_isLogin) {
      final String name = _fullNameController.text.trim();
      if (name.isEmpty) {
        _show('Full name is required.');
        return;
      }
    }

    try {
      setState(() => _loading = true);
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        final UserCredential credential =
            await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final User? user = credential.user;
        if (user != null) {
          await _userFirestore.createUserProfile(
            uid: user.uid,
            email: user.email ?? email,
            fullName: _fullNameController.text.trim(),
            designation: _designation,
            signupPassword: password,
          );
        }
      }
      await AuthSessionPreferences.setKeepLoggedIn(_keepLoggedIn);
    } on FirebaseAuthException catch (e) {
      _show(e.message ?? 'Authentication failed.');
    } on FirebaseException catch (e) {
      // If Firestore profile creation fails after sign-up, remove the just-created
      // Auth user too (best effort) so no orphan login remains.
      if (!_isLogin) {
        try {
          await FirebaseAuth.instance.currentUser?.delete();
        } catch (_) {
          // Ignore cleanup failures (e.g. transient network); sign-out still runs.
        }
      }
      await FirebaseAuth.instance.signOut();
      _show(
        e.code == 'permission-denied'
            ? 'Firestore blocked the user profile (permission denied). In Firebase Console → Firestore → Rules, paste the rules from this project\'s firestore.users block and click Publish. Then sign up again.'
            : (e.message ?? 'Could not save your user profile.'),
      );
    } catch (_) {
      _show('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openPrivacyPolicy() async {
    try {
      final bool opened = await AppLegalUrls.openPrivacyPolicy();
      if (!opened && mounted) {
        _show('Could not open the privacy policy link.');
      }
    } catch (_) {
      if (mounted) {
        _show('Could not open the privacy policy link.');
      }
    }
  }

  void _show(String msg) {
    final ScaffoldMessengerState? root = rootScaffoldMessengerKey.currentState;
    if (root != null) {
      root.showSnackBar(SnackBar(content: Text(msg)));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      _isLogin ? 'LOGIN' : 'SIGN UP',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 16),
                    if (!_isLogin) ...<Widget>[
                      TextField(
                        controller: _fullNameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _designation,
                        decoration: const InputDecoration(
                          labelText: 'Designation',
                        ),
                        items: userDesignationOptions
                            .map(
                              (String d) => DropdownMenuItem<String>(
                                value: d,
                                child: Text(d),
                              ),
                            )
                            .toList(),
                        onChanged: _loading
                            ? null
                            : (String? value) {
                                if (value != null) {
                                  setState(() => _designation = value);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        ),
                      ),
                    ),
                    if (!_isLogin) ...<Widget>[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmController,
                        obscureText: _obscureConfirm,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _obscureConfirm = !_obscureConfirm;
                              });
                            },
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _keepLoggedIn,
                      onChanged: _loading
                          ? null
                          : (bool? v) {
                              if (v != null) {
                                setState(() => _keepLoggedIn = v);
                              }
                            },
                      title: const Text('Keep me logged in'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isLogin ? 'Login' : 'Create Account'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () {
                              setState(() {
                                _isLogin = !_isLogin;
                                if (_isLogin) {
                                  _fullNameController.clear();
                                  _designation =
                                      userDesignationOptions.first;
                                }
                              });
                            },
                      child: Text(
                        _isLogin
                            ? 'No account? Sign up'
                            : 'Already have account? Login',
                      ),
                    ),
                    TextButton(
                      onPressed: _loading ? null : _openPrivacyPolicy,
                      child: const Text('Privacy Policy'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
