import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ims/features/auth/data/profile_storage_service.dart';
import 'package:ims/features/auth/data/user_firestore_service.dart';
import 'package:ims/core/legal/app_legal_urls.dart';
import 'package:ims/features/auth/domain/user_profile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserFirestoreService _userFirestore = UserFirestoreService();
  final ProfileStorageService _profileStorage = ProfileStorageService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;
  UserProfile? _profile;
  XFile? _pickedImage;
  bool _removePhoto = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _loading = false;
        _error = 'Not signed in.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final UserProfile? profile = await _userFirestore.getUserProfile(user.uid);
      if (!mounted) {
        return;
      }
      if (profile == null) {
        setState(() {
          _profile = null;
          _loading = false;
          _error = 'No Firestore profile found for this account.';
        });
        return;
      }
      _fullNameController.text = profile.fullName;
      _emailController.text = profile.email;
      setState(() {
        _profile = profile;
        _pickedImage = null;
        _removePhoto = false;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _pickPhoto() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (image != null && mounted) {
      setState(() {
        _pickedImage = image;
        _removePhoto = false;
      });
    }
  }

  Future<void> _save() async {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null || _profile == null) {
      return;
    }
    final String name = _fullNameController.text.trim();
    final String email = _emailController.text.trim();
    if (name.isEmpty) {
      _snack('Full name is required.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      _snack('Enter a valid email.');
      return;
    }

    setState(() => _saving = true);
    try {
      String? newPhotoUrl;
      if (_pickedImage != null) {
        newPhotoUrl = await _profileStorage.uploadProfilePhoto(
          uid: user.uid,
          file: File(_pickedImage!.path),
        );
      }

      final bool emailChanged =
          email.toLowerCase() != (user.email ?? '').toLowerCase();
      if (emailChanged) {
        // firebase_auth 6.x uses verifyBeforeUpdateEmail instead of updateEmail.
        await user.verifyBeforeUpdateEmail(email);
      }

      await _userFirestore.updateMyProfile(
        uid: user.uid,
        fullName: name,
        email: email,
        photoUrl: newPhotoUrl,
        clearPhoto: _removePhoto && _pickedImage == null,
      );

      if (!mounted) {
        return;
      }
      _snack('Profile updated.');
      await _load();
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        _snack(
          e.code == 'requires-recent-login'
              ? 'Email change needs recent login. Sign out, sign in, try again.'
              : (e.message ?? 'Could not update email in Firebase Auth.'),
        );
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _snack(e.message ?? 'Update failed.');
      }
    } catch (e) {
      if (mounted) {
        _snack(e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openPrivacyPolicy() async {
    try {
      final bool opened = await AppLegalUrls.openPrivacyPolicy();
      if (!mounted) {
        return;
      }
      if (!opened) {
        _snack('Could not open the privacy policy link.');
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      _snack('Could not open the privacy policy link.');
    }
  }

  ImageProvider? _avatarProvider() {
    if (_pickedImage != null) {
      return FileImage(File(_pickedImage!.path));
    }
    if (!_removePhoto && _profile?.photoUrl != null) {
      return NetworkImage(_profile!.photoUrl!);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final User? authUser = FirebaseAuth.instance.currentUser;
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My profile'),
        actions: <Widget>[
          if (_profile != null && !_loading)
            IconButton(
              onPressed: _saving ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Reload',
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : authUser == null
              ? Center(child: Text(_error ?? 'Not signed in.'))
              : _profile == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _error ?? 'No profile data.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Center(
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: <Widget>[
                                CircleAvatar(
                                  radius: 56,
                                  backgroundColor:
                                      theme.colorScheme.surfaceContainerHighest,
                                  backgroundImage: _avatarProvider(),
                                  child: _avatarProvider() == null
                                      ? Icon(
                                          Icons.person_rounded,
                                          size: 56,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        )
                                      : null,
                                ),
                                Material(
                                  color: theme.colorScheme.primary,
                                  shape: const CircleBorder(),
                                  child: IconButton(
                                    onPressed: _saving ? null : _pickPhoto,
                                    icon: const Icon(Icons.photo_camera_rounded),
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_profile!.photoUrl != null || _pickedImage != null)
                            Align(
                              alignment: Alignment.center,
                              child: TextButton(
                                onPressed: _saving
                                    ? null
                                    : () {
                                        setState(() {
                                          _pickedImage = null;
                                          _removePhoto = true;
                                        });
                                      },
                                child: const Text('Remove photo'),
                              ),
                            ),
                          const SizedBox(height: 20),
                          Text(
                            'Role: ${_profile!.designation}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _fullNameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                            ),
                          ),
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: Text(_saving ? 'Saving…' : 'Save profile'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _saving ? null : _openPrivacyPolicy,
                            child: const Text('Privacy Policy'),
                          ),
                        ],
                      ),
                    ),
    );
  }
}
